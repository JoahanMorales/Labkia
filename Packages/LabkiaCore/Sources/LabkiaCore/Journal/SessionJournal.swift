import Foundation

/// El diario de la sesión: guarda el flujo mientras pasa, en bloques inmutables (`docs/data/DATA.md` §1.4 y §1.5).
///
/// - `begin` guarda la sesión ("en curso") y su contexto completo, para poder reproducirla.
/// - Cada `journalChunkSeconds` (2 s) de audio medido se escribe un `StreamChunk` con sus niveles y las palabras
///   que llegaron en ese tramo. Un bloque escrito nunca se reescribe; `flush` escribe lo pendiente (la app lo llama
///   al pasar a segundo plano y al terminar). Si la app se cae, se pierde como mucho el bloque sin escribir.
/// - `recoverInterrupted`, al abrir, marca "interrumpida" toda sesión que quedó "en curso".
/// - `timeline(for:)` reconstruye la sesión como `Timeline` para `Replay` o para re-evaluarla con un motor nuevo.
public actor SessionJournal {
    private let store: any EventStore
    private let clock: any LabkiaClock
    private let config: DetectorConfig
    private var sessionID: UUID?
    private var sequence = 0
    private var frames: [AudioFrame] = []
    private var words: [RecognizedWord] = []

    public init(store: any EventStore, clock: any LabkiaClock, config: DetectorConfig = .v0) {
        self.store = store
        self.clock = clock
        self.config = config
    }

    public func begin(session: Session, context: SessionContext) async throws {
        try await flush()   // lo pendiente de la sesión anterior se guarda antes de empezar otra
        var started = session
        started.status = .enCurso
        sessionID = session.id
        sequence = 0
        frames = []
        words = []
        try await store.upsert(started)
        try await store.append(.sessionContext(context))
    }

    public func record(_ frame: AudioFrame) async throws {
        if let first = frames.first, frame.t - first.t >= config.journalChunkSeconds - 1e-9 {
            try await flush()
        }
        frames.append(frame)
    }

    public func record(_ word: RecognizedWord) async throws {
        words.append(word)
    }

    public func flush() async throws {
        guard let sessionID, !frames.isEmpty || !words.isEmpty else { return }
        var generator = SystemRandomNumberGenerator()
        let chunk = StreamChunk(id: RecordID.make(at: clock.now, using: &generator), sessionID: sessionID,
                                sequence: sequence, frames: frames, words: words)
        frames = []
        words = []
        sequence += 1
        try await store.append(.streamChunk(chunk))
    }

    /// Al abrir la app: las sesiones que quedaron "en curso" pasan a "interrumpida", con lo que alcanzó a guardarse.
    /// Su fin es el final del último bloque guardado.
    public static func recoverInterrupted(store: any EventStore, clock: any LabkiaClock) async throws -> [Session] {
        var recovered: [Session] = []
        for var session in try await store.sessions(scriptID: nil) where session.status == .enCurso {
            let chunks = try await storedChunks(session.id, store: store)
            let lastFrame = chunks.last?.frames.last
            let seconds = lastFrame.map { (($0.t + DetectorConfig.v0.frameSeconds) * 1000).rounded() / 1000 } ?? 0
            session.status = .interrumpida
            session.endedAt = session.startedAt.addingTimeInterval(seconds)
            try await store.upsert(session)
            recovered.append(session)
        }
        return recovered
    }

    /// Una sesión guardada como `Timeline`, para reproducirla con `TimelineReplayer` o re-evaluarla con un motor nuevo.
    /// Los eventos quedan en el orden en que llegaron (por `t`; a igual `t`, niveles antes que palabras).
    public static func timeline(for sessionID: UUID, store: any EventStore) async throws -> Timeline {
        var events: [(event: TimelineEvent, rank: Int, order: Int)] = []
        for chunk in try await storedChunks(sessionID, store: store) {
            for frame in chunk.frames { events.append((.level(frame), 0, events.count)) }
            for word in chunk.words { events.append((.word(word), 1, events.count)) }
        }
        events.sort { ($0.event.t, $0.rank, $0.order) < ($1.event.t, $1.rank, $1.order) }
        return Timeline(name: "sesion-\(sessionID.uuidString)", frameSeconds: DetectorConfig.v0.frameSeconds,
                        expected: [], events: events.map(\.event))
    }

    private static func storedChunks(_ sessionID: UUID, store: any EventStore) async throws -> [StreamChunk] {
        try await store.records(sessionID: sessionID)
            .compactMap { if case .streamChunk(let chunk) = $0 { chunk } else { nil } }
            .sorted { $0.sequence < $1.sequence }
    }
}
