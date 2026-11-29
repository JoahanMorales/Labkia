import Foundation

/// Registra lo que pasa en una sesión como hechos inmutables (`docs/data/DATA.md`): pistas, etiquetas y
/// momentos candidatos. Nunca guarda audio.
///
/// - Una traba con pista se guarda como un solo `CueEvent` al resolverse: cuando el puntero avanza (retomó) o al
///   cerrar la sesión (no retomó). El flujo crudo para reconstruirla si la app se cae lo guarda el diario (LBK-037).
/// - Etiqueta implícita al retomar: "sobraba" si retomó antes de `implicitUnneededSeconds` desde la pista; si no,
///   "necesaria" (la pista repite desde el puntero, así que retomar después de ella es retomar con ella).
/// - Las etiquetas del usuario se agregan; vale la más reciente del usuario y, si no hay, la implícita.
public actor SessionRecorder {
    private struct PendingCue {
        let id: UUID
        let t: Double
        let segment: Segment
        let wordIndex: Int
        let trigger: CueTrigger
        let silenceBefore: Double
        var maxLevel: CueLevel
        let anticipated: Bool
    }

    private let store: any EventStore
    private let clock: any LabkiaClock
    private let config: DetectorConfig
    private var session: Session
    private var pending: PendingCue?

    public init(store: any EventStore, clock: any LabkiaClock, session: Session, config: DetectorConfig = .v0) {
        self.store = store
        self.clock = clock
        self.session = session
        self.config = config
    }

    public func start() async throws {
        session.status = .enCurso
        try await store.upsert(session)
    }

    /// Sonó una pista nueva (primer escalón) en `t` segundos de la sesión. Si había otra pendiente (no retomó y
    /// se trabó otra vez), la anterior se guarda primero como "no retomó": nunca se pierde una traba.
    public func cueStarted(t: Double, segment: Segment, wordIndex: Int, trigger: CueTrigger, silenceBefore: Double,
                           level: CueLevel, anticipated: Bool) async throws {
        if let previous = pending {
            pending = nil
            try await store.append(.cueEvent(event(for: previous, resumed: false, secondsToResume: nil)))
        }
        pending = PendingCue(id: newID(), t: t, segment: segment, wordIndex: wordIndex,
                             trigger: trigger, silenceBefore: silenceBefore, maxLevel: level, anticipated: anticipated)
    }

    /// La misma traba subió de escalón.
    public func cueEscalated(to level: CueLevel) {
        guard var cue = pending else { return }
        cue.maxLevel = max(cue.maxLevel, level)
        pending = cue
    }

    /// El puntero avanzó con una palabra dicha en `spokenAt`: si había una pista pendiente, el usuario retomó.
    public func pointerAdvanced(spokenAt: Double) async throws {
        guard let cue = pending else { return }
        pending = nil
        let secondsToResume = max(0, spokenAt - cue.t)
        try await store.append(.cueEvent(event(for: cue, resumed: true, secondsToResume: secondsToResume)))
        let implicit: CueLabel = secondsToResume < config.implicitUnneededSeconds ? .sobraba : .necesaria
        try await store.append(.cueLabel(CueLabelEvent(id: newID(), cueEventID: cue.id,
                                                       sessionID: session.id, source: .implicita, label: implicit,
                                                       createdAt: clock.now)))
    }

    /// Un momento candidato (silencio o atasco); se guarda si dura al menos `candidateMinSilenceSeconds` o es un
    /// atasco. El motor llama una vez por episodio (al dar pista o al terminar el silencio).
    public func candidate(_ decision: DoubtDecision, alignment: AlignmentState, signals: [String: Double] = [:]) async throws {
        guard decision.measuredSilence >= config.candidateMinSilenceSeconds - 1e-9 || decision.trigger == .atasco else { return }
        try await store.append(.candidate(CandidateDecision(id: newID(), sessionID: session.id,
                                                            segmentIndex: alignment.segmentIndex,
                                                            wordIndex: alignment.wordIndex, signals: signals,
                                                            decision: decision)))
    }

    /// La respuesta del usuario a "¿la necesitabas?". Se agrega; no reemplaza las anteriores.
    public func label(event: UUID, as label: CueLabel) async throws {
        try await store.append(.cueLabel(CueLabelEvent(id: newID(), cueEventID: event,
                                                       sessionID: session.id, source: .usuario, label: label,
                                                       createdAt: clock.now)))
    }

    /// Cierra la sesión: resuelve la pista pendiente (no retomó) y guarda estado, fin y estadísticas.
    /// `t` son los segundos de sesión transcurridos; las palabras por minuto salen de ahí.
    @discardableResult
    public func finish(at t: Double, status: SessionStatus = .completa, wordsSpoken: Int, fillers: Int,
                       completion: Double?) async throws -> Session {
        // Cerrar dos veces no reescribe la sesión ya cerrada.
        if session.status != .enCurso, session.endedAt != nil { return session }
        if let cue = pending {
            pending = nil
            try await store.append(.cueEvent(event(for: cue, resumed: false, secondsToResume: nil)))
        }
        session.status = status
        session.endedAt = clock.now
        session.wordsPerMinute = t > 0 ? Double(wordsSpoken) / (t / 60) : nil
        session.fillerCount = fillers
        session.completion = completion
        try await store.upsert(session)
        return session
    }

    /// La etiqueta que vale para una pista: la del usuario más reciente; si no hay, la implícita más reciente.
    /// "Más reciente" es la última agregada (los hechos se guardan en orden), así un empate de hora no es arbitrario.
    public static func effectiveLabel(for eventID: UUID, in records: [Record]) -> CueLabel? {
        let labels = records.compactMap { record -> CueLabelEvent? in
            if case .cueLabel(let label) = record, label.cueEventID == eventID { label } else { nil }
        }
        return (labels.last { $0.source == .usuario } ?? labels.last)?.label
    }

    private func newID() -> UUID {
        var generator = SystemRandomNumberGenerator()
        return RecordID.make(at: clock.now, using: &generator)
    }

    private func event(for cue: PendingCue, resumed: Bool, secondsToResume: Double?) -> CueEvent {
        CueEvent(id: cue.id, sessionID: session.id, t: cue.t, segmentStableID: cue.segment.stableID,
                 segmentIndex: cue.segment.index, wordIndex: cue.wordIndex, trigger: cue.trigger,
                 silenceBefore: cue.silenceBefore, maxLevel: cue.maxLevel, anticipated: cue.anticipated,
                 resumed: resumed, secondsToResume: secondsToResume)
    }
}
