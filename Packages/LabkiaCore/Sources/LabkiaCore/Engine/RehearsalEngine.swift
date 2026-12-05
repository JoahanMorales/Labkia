import Foundation

/// Lo que el motor le avisa a la pantalla.
public enum EngineOutput: Sendable, Equatable {
    case cue(Cue, DoubtDecision)
    case cancelled(Cue)
    case advanced(AlignmentState)
    /// Aviso visual temprano (`previewFraction`): las palabras que vendrían en la pista, sin sonido. No es una pista:
    /// no suena ni se guarda. Lo reemplaza la pista (`cue`) o lo retira `previewCleared`.
    case preview(Cue)
    /// El aviso visual se retira: volvió la voz o avanzó el puntero antes de la pista.
    case previewCleared(Cue)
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
/// - Con `escalateFromCueEnd`, la espera para subir de escalón cuenta desde el fin de la pista (lo que informa
///   `CueSpeaking.duration(of:)` o, si no lo sabe, 0.4 s por palabra): el usuario oye la pista completa y tiene
///   `escalationDelaySeconds` para seguir antes de oír la siguiente.
/// - Con `bargeInLevelFactor`, dentro de la ventana de eco la voz sostenida `resumedVoiceSeconds` con RMS de al menos
///   ese factor × el nivel de voz habitual del usuario cancela la pista: habla encima, no es el eco (la cancelación
///   de eco del sistema deja el eco débil). El nivel habitual es la mediana de los bloques con voz recientes cuando
///   no hay pista activa.
/// - Con `previewFraction`, al llegar el silencio a esa fracción del umbral sale una vez `preview` con la pista que
///   vendría, sin sonido ni registro; se retira (`previewCleared`) si vuelve la voz o avanza el puntero.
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
        /// Lo que dura la última pista: la duración real si `CueSpeaking` la informa; si no, 0.4 s por palabra.
        var duration: Double
        /// Desde cuándo hay voz fuerte (`bargeInLevelFactor`) dentro del eco de la última pista.
        var loudSince: Double?

        /// Fin de la última pista (sin la cola `echoTailSeconds`): no hay señal de fin de reproducción en `CueSpeaking`.
        var echoEnd: Double { lastAt + duration }
    }

    /// Lo que dura cada palabra de una pista hablada, estimado (la voz sintética dice ~150 palabras por minuto).
    static let cueSecondsPerWord = 0.4
    /// Voz continua que cuenta como "volvió a hablar" pasado el eco (una palabra corta dura ~0.3 s).
    static let resumedVoiceSeconds = 0.25

    /// Cuánto antes del silencio pudo empezar a decirse la última palabra (las palabras duran ~0.2–0.6 s).
    static let recognitionTailSeconds = 0.7

    /// Bloques con voz recientes con que se mide el nivel de voz habitual (150 × 20 ms = 3 s de voz).
    static let voiceLevelWindow = 150
    /// Bloques con voz necesarios antes de confiar en ese nivel (0.2 s).
    static let voiceLevelMinimum = 10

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
    /// RMS de los bloques con voz recientes sin pista activa (`bargeInLevelFactor`).
    private var voiceLevels: [Double] = []
    /// El aviso visual en pantalla y el silencio en que salió (uno por silencio).
    private var preview: Cue?
    private var previewSilenceStart: Double?
    private var now = 0.0
    /// Cuándo se dijo la última palabra que avanzó el puntero y los huecos recientes entre avances (ritmo, LBK-065).
    private var lastAdvanceAt: Double?
    private var advanceGaps: [Double] = []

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
        if config.bargeInLevelFactor > 0, active == nil, !state.isSilent {
            voiceLevels.append(frame.rms)
            if voiceLevels.count > Self.voiceLevelWindow { voiceLevels.removeFirst(voiceLevels.count - Self.voiceLevelWindow) }
        }

        if var cue = active {
            if config.cancelOnResumedVoice || config.bargeInLevelFactor > 0 {
                let echoEnd = cue.echoEnd + config.echoTailSeconds
                if state.isSilent {
                    cue.voicedSince = nil
                    cue.loudSince = nil
                } else if frame.t < echoEnd - 1e-9 {
                    // Dentro del eco: solo cuenta la voz bastante más fuerte que el eco (el usuario hablando encima).
                    cue.voicedSince = nil
                    if config.bargeInLevelFactor > 0, voiceLevels.count >= Self.voiceLevelMinimum,
                       let level = PauseDetector.median(voiceLevels), frame.rms >= config.bargeInLevelFactor * level - 1e-12 {
                        let since = cue.loudSince ?? frame.t
                        cue.loudSince = since
                        if now - since >= Self.resumedVoiceSeconds - 1e-9 { return await cancelActive() }
                    } else {
                        cue.loudSince = nil
                    }
                } else if config.cancelOnResumedVoice {
                    let since = cue.voicedSince ?? frame.t
                    cue.voicedSince = since
                    if now - since >= Self.resumedVoiceSeconds - 1e-9 { return await cancelActive() }
                }
                active = cue
            }
            // Traba en curso: sube de escalón mientras el puntero no avance y no se llegue al tope.
            let waitFrom = config.escalateFromCueEnd ? cue.echoEnd : cue.lastAt
            guard cue.count < config.maxCuesPerEpisode,
                  now - waitFrom >= config.escalationDelaySeconds - 1e-9,
                  let next = CueLadder.next(after: cue.cue.level, at: cue.alignment, in: segments, prior: cue.prior,
                                            config: config) else { return [] }
            cue.cue = next
            cue.lastAt = now
            cue.count += 1
            cue.voicedSince = nil
            cue.loudSince = nil
            cue.duration = Self.estimatedDuration(of: next)
            active = cue
            startCooldown(for: next)
            await speaker.play(next)
            await refineDuration(of: next, startedAt: cue.startedAt, count: cue.count)
            await recorder?.cueEscalated(to: next.level)
            let decision = DoubtDecision(t: now, shouldCue: true, level: next.level, trigger: nil,
                                         reason: "sigue la traba: \(next.level.rawValue)", measuredSilence: state.silenceDuration,
                                         threshold: config.escalationDelaySeconds, anticipated: next.anticipated)
            return [.cue(next, decision)]
        }

        // Al volver la voz, el silencio que terminó queda como momento candidato y el aviso visual se retira.
        var outputs: [EngineOutput] = []
        if !state.isSilent {
            if let (decision, at) = quietDecision {
                quietDecision = nil
                try await recorder?.candidate(decision, alignment: at)
            }
            if let shown = clearPreview() { outputs.append(shown) }
        }

        if let resumed = resumedVoiceAt {
            guard state.isSilent, let silenceStart = state.silenceStart, silenceStart >= resumed - 1e-9 else { return outputs }
            resumedVoiceAt = nil
        }

        if state.isSilent, recognitionAvailable, let silenceStart = state.silenceStart,
           latestSpokenAt < silenceStart - Self.recognitionTailSeconds,
           now - silenceStart < config.maxRecognitionWaitSeconds {
            return outputs   // la última palabra dicha antes del silencio todavía viene en camino
        }

        let (stableID, word) = target(of: alignment)
        let prior = stableID.map { priors($0, word) } ?? .neutral
        let decision = detector.decide(silence: state, alignment: alignment, baseline: baseline, prior: prior, now: now,
                                       recognitionAvailable: recognitionAvailable,
                                       risk: risk(at: alignment, prior: prior))
        guard decision.shouldCue else {
            if state.isSilent {
                quietDecision = (decision, alignment)
                if let shown = previewIfDue(state, decision: decision, alignment: alignment, prior: prior) {
                    outputs.append(shown)
                }
            }
            return outputs
        }
        guard let cue = CueLadder.next(after: nil, at: alignment, in: segments, prior: prior, config: config),
              let segment = segments.first(where: { $0.index == cue.segmentIndex }) else { return outputs }
        if inCooldown(cue) {
            // Enfriamiento: ya hubo pista en esta oración. El silencio queda como candidato sin pista.
            if state.isSilent {
                quietDecision = (DoubtDecision(t: decision.t, shouldCue: false, level: nil, trigger: nil,
                                               reason: decision.reason + ": enfriamiento, ya hubo pista en esta oración",
                                               measuredSilence: decision.measuredSilence, threshold: decision.threshold,
                                               anticipated: false), alignment)
            }
            return outputs
        }
        quietDecision = nil
        // La pista reemplaza al aviso visual (la pantalla lo cambia por la pista; no hace falta retirarlo).
        preview = nil
        let startedAt = now
        active = ActiveCue(cue: cue, lastAt: now, alignment: alignment, prior: prior, startedAt: startedAt,
                           duration: Self.estimatedDuration(of: cue))
        startCooldown(for: cue)
        await speaker.play(cue)
        await refineDuration(of: cue, startedAt: startedAt, count: 1)
        try await recorder?.candidate(decision, alignment: alignment)
        try await recorder?.cueStarted(t: now, segment: segment, wordIndex: cue.startWord,
                                       trigger: decision.trigger ?? .silencio,
                                       silenceBefore: decision.measuredSilence, level: cue.level,
                                       anticipated: cue.anticipated)
        return outputs + [.cue(cue, decision)]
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
        noteAdvance(spokenAt: word.spokenAt)
        var outputs: [EngineOutput] = []
        if let shown = clearPreview() { outputs.append(shown) }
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

    /// Lo que dura una pista mientras la voz no diga otra cosa: 0.4 s por palabra.
    private static func estimatedDuration(of cue: Cue) -> Double { Double(cue.wordCount) * cueSecondsPerWord }

    /// Cambia la duración estimada por la que informa la voz, solo si esa pista sigue activa en el mismo escalón.
    /// `active` se fija antes de cualquier `await`: si no, una palabra que avanza el puntero mientras se espera (las
    /// palabras y el audio llegan por tareas distintas) podría ver una traba a medias o revivir una pista cancelada.
    private func refineDuration(of cue: Cue, startedAt: Double, count: Int) async {
        guard let seconds = await speaker.duration(of: cue), seconds.isFinite, seconds >= 0,
              var current = active, current.startedAt == startedAt, current.count == count, current.cue == cue
        else { return }
        current.duration = seconds
        active = current
    }

    private func inCooldown(_ cue: Cue) -> Bool {
        guard let cooldown else { return false }
        return cooldown.segmentIndex == cue.segmentIndex && now < cooldown.until - 1e-9
    }

    /// El aviso visual, una vez por silencio, al llegar a `previewFraction` del umbral (nunca durante el enfriamiento,
    /// porque ahí no vendrá pista).
    private func previewIfDue(_ state: PauseState, decision: DoubtDecision, alignment: AlignmentState,
                              prior: PositionPrior) -> EngineOutput? {
        guard config.previewFraction > 0, preview == nil, let silenceStart = state.silenceStart,
              previewSilenceStart != silenceStart, decision.threshold.isFinite,
              decision.measuredSilence >= config.previewFraction * decision.threshold - 1e-9,
              let cue = CueLadder.next(after: nil, at: alignment, in: segments, prior: prior, config: config),
              !inCooldown(cue) else { return nil }
        preview = cue
        previewSilenceStart = silenceStart
        return .preview(cue)
    }

    /// Retira el aviso visual si hay uno en pantalla.
    private func clearPreview() -> EngineOutput? {
        guard let shown = preview else { return nil }
        preview = nil
        return .previewCleared(shown)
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

    /// Huecos entre avances que se guardan para el ritmo, y lo más que cuenta uno (una pausa larga no es ritmo).
    static let rhythmWindow = 20
    static let rhythmMaxGapSeconds = 2.0

    /// Anota el hueco entre esta palabra y la anterior que avanzó el puntero.
    private func noteAdvance(spokenAt: Double) {
        defer { lastAdvanceAt = max(lastAdvanceAt ?? spokenAt, spokenAt) }
        guard config.riskFloorSeconds > 0, let last = lastAdvanceAt else { return }
        let gap = spokenAt - last
        guard gap > 0, gap <= Self.rhythmMaxGapSeconds else { return }
        advanceGaps.append(gap)
        if advanceGaps.count > Self.rhythmWindow { advanceGaps.removeFirst(advanceGaps.count - Self.rhythmWindow) }
    }

    /// El riesgo de traba en la posición actual (LBK-065); nil con el riesgo apagado.
    private func risk(at alignment: AlignmentState, prior: PositionPrior) -> RiskScore? {
        guard config.riskFloorSeconds > 0 else { return nil }
        var text = 0.0
        if let segment = segments.first(where: { $0.index == alignment.segmentIndex }),
           alignment.wordIndex < segment.words.count {
            let tokens = SpokenTokens.of(segment)
            text = RiskScore.text(of: tokens[alignment.wordIndex], isSentenceStart: alignment.wordIndex == 0)
        }
        // El ritmo necesita algunos huecos para tener una mediana que valga; el último se compara con los anteriores.
        var rhythm = 0.0
        if advanceGaps.count >= 4, let last = advanceGaps.last {
            rhythm = RiskScore.rhythm(lastGap: last, medianGap: PauseDetector.median(Array(advanceGaps.dropLast())))
        }
        return RiskScore.combine(prior: prior, text: text, rhythm: rhythm, config: config)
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
