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
/// - Una traba sube corta → media → larga cada `escalationDelaySeconds` mientras el puntero no avance, hasta
///   `maxCuesPerEpisode` pistas. Un avance del puntero la cancela. Con `cancelOnResumedVoice` también la cancela la
///   voz del usuario: una palabra que no es eco de la pista, o voz sostenida `resumedVoiceSeconds` pasado el fin
///   estimado de la pista + `echoTailSeconds` (antes de eso, el micrófono capta la propia pista). Tras callarse así,
///   no empieza otra traba hasta un silencio nuevo o un avance del puntero.
/// - Con `cueCooldownSeconds`, tras una pista no empieza otra traba en la misma oración hasta que el puntero pase a
///   otra oración o pase ese tiempo desde la última pista (el silencio queda como candidato sin pista).
/// - Cada pista y cada momento candidato (uno por episodio) van a `SessionRecorder`.
public actor RehearsalEngine {
    private struct ActiveCue {
        var cue: Cue
        var lastAt: Double
        let alignment: AlignmentState
        let prior: PositionPrior
        let startedAt: Double
        var count = 1
        /// Desde cuándo hay voz pasado el eco de la última pista (nil = silencio o aún dentro del eco).
        var voicedSince: Double?

        /// Fin estimado del eco de la última pista: no hay señal de fin de reproducción en `CueSpeaking`.
        var echoEnd: Double { lastAt + Double(cue.wordCount) * RehearsalEngine.cueSecondsPerWord }
    }

    /// Lo que dura cada palabra de una pista hablada, estimado (la voz sintética dice ~150 palabras por minuto).
    static let cueSecondsPerWord = 0.4
    /// Voz continua que cuenta como "volvió a hablar" pasado el eco (una palabra corta dura ~0.3 s).
    static let resumedVoiceSeconds = 0.25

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
    /// Oración de la última pista y hasta cuándo no se da otra traba ahí (`cueCooldownSeconds`).
    private var cooldown: (segmentIndex: Int, until: Double)?
    /// Cuándo se calló una pista porque el usuario volvió a hablar: no empieza otra traba hasta un silencio nuevo
    /// o un avance del puntero (si no, la regla de atasco la volvería a dar mientras siga hablando).
    private var resumedVoiceAt: Double?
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
            if config.cancelOnResumedVoice {
                let echoEnd = cue.echoEnd + config.echoTailSeconds
                if state.isSilent || frame.t < echoEnd - 1e-9 {
                    cue.voicedSince = nil
                } else {
                    let since = cue.voicedSince ?? frame.t
                    cue.voicedSince = since
                    if now - since >= Self.resumedVoiceSeconds - 1e-9 { return await cancelActive() }
                }
                active = cue
            }
            // Traba en curso: sube de escalón mientras el puntero no avance y no se llegue al tope.
            guard cue.count < config.maxCuesPerEpisode,
                  now - cue.lastAt >= config.escalationDelaySeconds - 1e-9,
                  let next = CueLadder.next(after: cue.cue.level, at: cue.alignment, in: segments, prior: cue.prior,
                                            config: config) else { return [] }
            cue.cue = next
            cue.lastAt = now
            cue.count += 1
            cue.voicedSince = nil
            active = cue
            startCooldown(for: next)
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

        if let resumed = resumedVoiceAt {
            guard state.isSilent, let silenceStart = state.silenceStart, silenceStart >= resumed - 1e-9 else { return [] }
            resumedVoiceAt = nil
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
        if let cooldown, cooldown.segmentIndex == cue.segmentIndex, now < cooldown.until - 1e-9 {
            // Enfriamiento: ya hubo pista en esta oración. El silencio queda como candidato sin pista.
            if state.isSilent {
                quietDecision = (DoubtDecision(t: decision.t, shouldCue: false, level: nil, trigger: nil,
                                               reason: decision.reason + ": enfriamiento, ya hubo pista en esta oración",
                                               measuredSilence: decision.measuredSilence, threshold: decision.threshold,
                                               anticipated: false), alignment)
            }
            return []
        }
        quietDecision = nil
        active = ActiveCue(cue: cue, lastAt: now, alignment: alignment, prior: prior, startedAt: now)
        startCooldown(for: cue)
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
        if let cooldown, targetSegment(of: state) != cooldown.segmentIndex { self.cooldown = nil }
        guard Self.position(of: state, offsets: offsets, segments: segments) > before else {
            // Una palabra que no avanza el puntero: si no es el eco de la pista, el usuario volvió a hablar.
            if config.cancelOnResumedVoice, let cue = active, word.spokenAt >= cue.startedAt - 1e-9,
               !isEcho(word, of: cue) {
                return await cancelActive()
            }
            return []
        }

        resumedVoiceAt = nil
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

    /// Cancela la pista en curso sin que el puntero avance (el usuario volvió a hablar). La traba sigue pendiente en
    /// `SessionRecorder` hasta que el puntero avance o empiece otra.
    private func cancelActive() async -> [EngineOutput] {
        guard let cue = active else { return [] }
        active = nil
        resumedVoiceAt = now
        await speaker.cancel()
        return [.cancelled(cue.cue)]
    }

    /// La oración donde caería una pista (al final de una oración, la siguiente), como en `CueLadder`.
    private func targetSegment(of alignment: AlignmentState) -> Int {
        guard let segment = segments.first(where: { $0.index == alignment.segmentIndex }) else { return alignment.segmentIndex }
        return alignment.wordIndex < segment.words.count ? alignment.segmentIndex : alignment.segmentIndex + 1
    }

    private func startCooldown(for cue: Cue) {
        guard config.cueCooldownSeconds > 0 else { return }
        cooldown = (cue.segmentIndex, now + config.cueCooldownSeconds)
    }

    /// Eco: una de las palabras de la pista, dicha mientras sonaba (más la cola `echoTailSeconds`).
    private func isEcho(_ word: RecognizedWord, of cue: ActiveCue) -> Bool {
        guard word.spokenAt < cue.echoEnd + config.echoTailSeconds,
              let segment = segments.first(where: { $0.index == cue.cue.segmentIndex }) else { return false }
        let text = TextNormalization.normalize(word.text)
        let end = min(segment.words.count, cue.cue.startWord + cue.cue.wordCount)
        return cue.cue.startWord < end && segment.words[cue.cue.startWord..<end].contains(text)
    }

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
