import Foundation

/// Lo que el motor le avisa a la pantalla.
public enum EngineOutput: Sendable, Equatable {
    case cue(Cue, DoubtDecision)
    case cancelled(Cue)
    case advanced(AlignmentState)
}

/// Une pausa, alineador, detector, escalera, sesión y diario (IDEA §4 pasos 2 a 4). Es la única pieza que usan la
/// app, el modo demostración y `Replay`, así todos deciden igual.
///
/// - Cada bloque de audio va al diario y al detector de pausas; si no hay traba en curso, se consultan las reglas.
/// - Sin reconocimiento, toda pausa se trata como media oración (no hay forma de saber dónde va el usuario).
/// - Antes de decidir el tipo de pausa espera la última palabra dicha antes del silencio (`recognitionTailSeconds`)
///   o, como mucho, `maxRecognitionWaitSeconds`: con reconocimiento lento la pista a media oración llega tarde, pero
///   nunca se da una falsa al final de una oración. Sin reconocimiento decide solo con el audio.
/// - Una traba sube corta → media → larga cada `escalationDelaySeconds` mientras el puntero no avance. El nivel del
///   micrófono no la interrumpe (eco de la propia pista); solo un avance del puntero la cancela.
/// - Cada pista y cada momento candidato (uno por episodio) van a `SessionRecorder`.
public actor RehearsalEngine {
    private struct ActiveCue {
        var cue: Cue
        var lastAt: Double
        let alignment: AlignmentState
        let prior: PositionPrior
    }

    /// Cuánto antes del silencio pudo empezar a decirse la última palabra (las palabras duran ~0.2–0.6 s).
    static let recognitionTailSeconds = 0.7

    private let segments: [Segment]
    private let speaker: any CueSpeaking
    private let recorder: SessionRecorder?
    private let journal: SessionJournal?
    private let config: DetectorConfig
    private let baseline: UserBaseline?
    private let priors: @Sendable (String, Int) -> PositionPrior
    private let recognitionAvailable: Bool
    private let detector: DoubtDetector
    private let offsets: [Int]
    private let totalWords: Int

    private var pause: PauseDetector
    private var aligner: ScriptAligner
    private var active: ActiveCue?
    private var latestSpokenAt = -Double.infinity
    private var quietDecision: (DoubtDecision, AlignmentState)?
    private var lastFillers = 0
    private var totalFillers = 0
    private var startPosition: Int
    private var now = 0.0

    public init(segments: [Segment], speaker: any CueSpeaking, recorder: SessionRecorder? = nil,
                journal: SessionJournal? = nil, config: DetectorConfig = .v0, baseline: UserBaseline? = nil,
                priors: @escaping @Sendable (String, Int) -> PositionPrior = { _, _ in .neutral },
                recognitionAvailable: Bool = true,
                rules: [any DoubtRule] = [SilenceRule(), StallRule()], startingAt segmentIndex: Int = 0) {
        self.segments = segments
        self.speaker = speaker
        self.recorder = recorder
        self.journal = journal
        self.config = config
        self.baseline = baseline
        self.priors = priors
        self.recognitionAvailable = recognitionAvailable
        detector = DoubtDetector(config: config, rules: rules)
        var offsets: [Int] = []
        var count = 0
        for segment in segments { offsets.append(count); count += segment.words.count }
        self.offsets = offsets
        totalWords = count
        pause = PauseDetector(config: config, baseline: baseline)
        aligner = ScriptAligner(segments: segments, config: config, startingAt: segmentIndex)
        startPosition = 0
        startPosition = Self.position(of: aligner.state, offsets: offsets, segments: segments)
    }

    public func process(_ frame: AudioFrame) async throws -> [EngineOutput] {
        try await journal?.record(frame)
        let state = pause.process(frame)
        now = frame.t + config.frameSeconds
        guard state.isCalibrated else { return [] }
        var alignment = aligner.state(at: now)
        // Sin reconocimiento no se sabe si la pausa es de fin de oración: se trata como media oración, con el umbral
        // adaptado a la pausa mediana del usuario (modo degradado de IDEA §7).
        if !recognitionAvailable { alignment.pauseContext = .midSentence }

        if var cue = active {
            // Traba en curso: sube de escalón mientras el puntero no avance (el micrófono no cuenta: eco).
            guard now - cue.lastAt >= config.escalationDelaySeconds - 1e-9,
                  let next = CueLadder.next(after: cue.cue.level, at: cue.alignment, in: segments, prior: cue.prior,
                                            config: config) else { return [] }
            cue.cue = next
            cue.lastAt = now
            active = cue
            await speaker.play(next)
            await recorder?.cueEscalated(to: next.level)
            let decision = DoubtDecision(t: now, shouldCue: true, level: next.level, trigger: nil,
                                         reason: "sigue la traba: \(next.level.rawValue)", measuredSilence: state.silenceDuration,
                                         threshold: config.escalationDelaySeconds, anticipated: next.anticipated)
            return [.cue(next, decision)]
        }

        // Al volver la voz, el silencio que terminó queda como momento candidato.
        if !state.isSilent, let (decision, at) = quietDecision {
            quietDecision = nil
            try await recorder?.candidate(decision, alignment: at)
        }

        if state.isSilent, recognitionAvailable, let silenceStart = state.silenceStart,
           latestSpokenAt < silenceStart - Self.recognitionTailSeconds,
           now - silenceStart < config.maxRecognitionWaitSeconds {
            return []   // la última palabra dicha antes del silencio todavía viene en camino
        }

        let (stableID, word) = target(of: alignment)
        let prior = stableID.map { priors($0, word) } ?? .neutral
        let decision = detector.decide(silence: state, alignment: alignment, baseline: baseline, prior: prior, now: now,
                                       recognitionAvailable: recognitionAvailable)
        guard decision.shouldCue else {
            if state.isSilent { quietDecision = (decision, alignment) }
            return []
        }
        guard let cue = CueLadder.next(after: nil, at: alignment, in: segments, prior: prior, config: config),
              let segment = segments.first(where: { $0.index == cue.segmentIndex }) else { return [] }
        quietDecision = nil
        active = ActiveCue(cue: cue, lastAt: now, alignment: alignment, prior: prior)
        await speaker.play(cue)
        try await recorder?.candidate(decision, alignment: alignment)
        try await recorder?.cueStarted(t: now, segment: segment, wordIndex: cue.startWord,
                                       trigger: decision.trigger ?? .silencio,
                                       silenceBefore: decision.measuredSilence, level: cue.level,
                                       anticipated: cue.anticipated)
        return [.cue(cue, decision)]
    }

    public func process(_ word: RecognizedWord) async throws -> [EngineOutput] {
        try await journal?.record(word)
        latestSpokenAt = max(latestSpokenAt, word.spokenAt)
        let before = Self.position(of: aligner.state, offsets: offsets, segments: segments)
        let state = aligner.advance(with: word)
        totalFillers += max(0, state.fillersSinceAdvance - lastFillers)
        lastFillers = state.fillersSinceAdvance
        guard Self.position(of: state, offsets: offsets, segments: segments) > before else { return [] }

        var outputs: [EngineOutput] = []
        if let cue = active {
            active = nil
            await speaker.cancel()
            outputs.append(.cancelled(cue.cue))
        }
        try await recorder?.pointerAdvanced(spokenAt: word.spokenAt)
        outputs.append(.advanced(state))
        return outputs
    }

    /// Cierra la sesión: escribe lo pendiente del diario y guarda estado y estadísticas.
    @discardableResult
    public func finish(at t: Double, status: SessionStatus = .completa) async throws -> Session? {
        try await journal?.flush()
        let reached = Self.position(of: aligner.state, offsets: offsets, segments: segments)
        let completion = totalWords > 0 ? Double(reached) / Double(totalWords) : nil
        return try await recorder?.finish(at: t, status: status, wordsSpoken: max(0, reached - startPosition),
                                          fillers: totalFillers, completion: completion)
    }

    /// El estado del alineador ahora (para la pantalla: oración resaltada).
    public var alignment: AlignmentState { aligner.state(at: now) }

    /// La oración y palabra donde caería la pista: si el puntero está al final de una oración, el inicio de la siguiente.
    private func target(of alignment: AlignmentState) -> (String?, Int) {
        guard let segment = segments.first(where: { $0.index == alignment.segmentIndex }) else { return (nil, 0) }
        if alignment.wordIndex < segment.words.count { return (segment.stableID, alignment.wordIndex) }
        let next = segments.first { $0.index == alignment.segmentIndex + 1 }
        return (next?.stableID, 0)
    }

    private static func position(of alignment: AlignmentState, offsets: [Int], segments: [Segment]) -> Int {
        guard let i = segments.firstIndex(where: { $0.index == alignment.segmentIndex }) else { return 0 }
        return offsets[i] + alignment.wordIndex
    }
}
