import Foundation

/// `EventStore` en memoria. Lo usan las pruebas, `Replay` y el modo demostración (que no debe guardar nada).
public actor InMemoryEventStore: EventStore {
    private var factIDs: Set<UUID> = []
    private var facts: [Record] = []
    private var scriptsByID: [UUID: Script] = [:]
    private var sessionsByID: [UUID: Session] = [:]

    public init() {}

    public func append(_ record: Record) {
        guard factIDs.insert(record.id).inserted else { return }
        facts.append(record)
    }

    public func upsert(_ script: Script) { scriptsByID[script.id] = script }
    public func upsert(_ session: Session) { sessionsByID[session.id] = session }

    public func scripts() -> [Script] {
        scriptsByID.values.sorted { $0.createdAt < $1.createdAt }
    }

    public func versions(scriptID: UUID) -> [ScriptVersion] {
        facts.compactMap { if case .scriptVersion(let v) = $0, v.scriptID == scriptID { v } else { nil } }
            .sorted { $0.createdAt < $1.createdAt }
    }

    public func sessions(scriptID: UUID?) -> [Session] {
        sessionsByID.values.filter { scriptID == nil || $0.scriptID == scriptID }
            .sorted { $0.startedAt < $1.startedAt }
    }

    public func records(sessionID: UUID) -> [Record] {
        facts.filter { $0.sessionID == sessionID }
    }

    public func deleteAll() {
        factIDs = []
        facts = []
        scriptsByID = [:]
        sessionsByID = [:]
    }

    /// Cuántos hechos hay (para pruebas).
    public var factCount: Int { facts.count }
}
