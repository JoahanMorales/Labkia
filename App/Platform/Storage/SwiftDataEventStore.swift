import Foundation
import LabkiaCore
import SwiftData

/// `EventStore` con SwiftData (docs/data/DATA.md): solo agrega hechos, nunca los modifica; guarda explícitamente
/// después de cada escritura (no depende del autoguardado) y trabaja fuera del hilo principal (`@ModelActor`).
@ModelActor
actor SwiftDataEventStore: EventStore {
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    func append(_ record: Record) throws {
        let id = record.id
        var existing = FetchDescriptor<StoredFact>(predicate: #Predicate { $0.id == id })
        existing.fetchLimit = 1
        guard try modelContext.fetchCount(existing) == 0 else { return }   // agregar dos veces no duplica
        modelContext.insert(StoredFact(id: id, kind: Self.kind(of: record), sessionID: record.sessionID,
                                       scriptID: Self.scriptID(of: record), createdAt: Self.createdAt(of: record),
                                       schemaVersion: currentSchemaVersion, payload: try encoder.encode(record)))
        try modelContext.save()
    }

    func upsert(_ script: Script) throws {
        let id = script.id
        let payload = try encoder.encode(script)
        if let stored = try modelContext.fetch(FetchDescriptor<StoredScript>(predicate: #Predicate { $0.id == id })).first {
            stored.payload = payload
        } else {
            modelContext.insert(StoredScript(id: id, createdAt: script.createdAt, payload: payload))
        }
        try modelContext.save()
    }

    func upsert(_ session: Session) throws {
        let id = session.id
        let payload = try encoder.encode(session)
        if let stored = try modelContext.fetch(FetchDescriptor<StoredSession>(predicate: #Predicate { $0.id == id })).first {
            stored.status = session.status.rawValue
            stored.payload = payload
        } else {
            modelContext.insert(StoredSession(id: id, scriptID: session.scriptID, startedAt: session.startedAt,
                                              status: session.status.rawValue, payload: payload))
        }
        try modelContext.save()
    }

    func scripts() throws -> [Script] {
        try modelContext.fetch(FetchDescriptor<StoredScript>(sortBy: [SortDescriptor(\.createdAt)]))
            .compactMap { $0.payload.flatMap { try? decoder.decode(Script.self, from: $0) } }
    }

    func versions(scriptID: UUID) throws -> [ScriptVersion] {
        let descriptor = FetchDescriptor<StoredFact>(predicate: #Predicate { $0.scriptID == scriptID },
                                                     sortBy: [SortDescriptor(\.createdAt)])
        return try modelContext.fetch(descriptor).compactMap(decode).compactMap {
            if case .scriptVersion(let version) = $0 { version } else { nil }
        }
    }

    func sessions(scriptID: UUID?) throws -> [Session] {
        let descriptor: FetchDescriptor<StoredSession>
        if let scriptID {
            descriptor = FetchDescriptor(predicate: #Predicate { $0.scriptID == scriptID }, sortBy: [SortDescriptor(\.startedAt)])
        } else {
            descriptor = FetchDescriptor(sortBy: [SortDescriptor(\.startedAt)])
        }
        return try modelContext.fetch(descriptor).compactMap { $0.payload.flatMap { try? decoder.decode(Session.self, from: $0) } }
    }

    /// Los hechos de una sesión en el orden en que ocurrieron (ids UUIDv7: ordenados por tiempo).
    func records(sessionID: UUID) throws -> [Record] {
        let descriptor = FetchDescriptor<StoredFact>(predicate: #Predicate { $0.sessionID == sessionID })
        return try modelContext.fetch(descriptor)
            .sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }
            .compactMap(decode)
    }

    /// Borra de verdad todos los datos del usuario (derecho de privacidad).
    func deleteAll() throws {
        try modelContext.delete(model: StoredFact.self)
        try modelContext.delete(model: StoredScript.self)
        try modelContext.delete(model: StoredSession.self)
        try modelContext.delete(model: StoredCache.self)
        try modelContext.save()
    }

    /// Guarda una caché derivada (se puede borrar y reconstruir).
    func saveCache<T: Encodable>(_ value: T, key: String, at date: Date) throws {
        let payload = try encoder.encode(value)
        if let stored = try modelContext.fetch(FetchDescriptor<StoredCache>(predicate: #Predicate { $0.key == key })).first {
            stored.payload = payload
            stored.updatedAt = date
        } else {
            modelContext.insert(StoredCache(key: key, updatedAt: date, payload: payload))
        }
        try modelContext.save()
    }

    func cache<T: Decodable>(_ type: T.Type, key: String) throws -> T? {
        try modelContext.fetch(FetchDescriptor<StoredCache>(predicate: #Predicate { $0.key == key })).first?
            .payload.flatMap { try? decoder.decode(T.self, from: $0) }
    }

    private func decode(_ fact: StoredFact) -> Record? {
        fact.payload.flatMap { try? decoder.decode(Record.self, from: $0) }
    }

    private static func kind(of record: Record) -> String {
        switch record {
        case .scriptVersion: "scriptVersion"
        case .sessionContext: "sessionContext"
        case .streamChunk: "streamChunk"
        case .cueEvent: "cueEvent"
        case .cueLabel: "cueLabel"
        case .candidate: "candidate"
        }
    }

    private static func scriptID(of record: Record) -> UUID? {
        if case .scriptVersion(let version) = record { version.scriptID } else { nil }
    }

    /// Fecha del hecho: la marca de tiempo del id UUIDv7 (48 bits de milisegundos), así el orden no depende del reloj
    /// del dispositivo que lo sincroniza.
    private static func createdAt(of record: Record) -> Date {
        let bytes = withUnsafeBytes(of: record.id.uuid) { Array($0) }
        let milliseconds = bytes.prefix(6).reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        return Date(timeIntervalSince1970: Double(milliseconds) / 1000)
    }
}
