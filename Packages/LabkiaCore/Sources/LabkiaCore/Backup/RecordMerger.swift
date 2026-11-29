import Foundation

/// Lo que agregó una restauración (para el resumen que ve el usuario).
public struct RestoreSummary: Sendable, Equatable {
    public var scriptsAdded: Int
    public var versionsAdded: Int
    public var sessionsAdded: Int
    /// Hechos de sesión agregados (todo lo que no es versión de guion).
    public var recordsAdded: Int
    /// Guiones, sesiones y hechos que ya estaban (mismo id) y no se duplicaron.
    public var alreadyPresent: Int

    public init(scriptsAdded: Int = 0, versionsAdded: Int = 0, sessionsAdded: Int = 0, recordsAdded: Int = 0,
                alreadyPresent: Int = 0) {
        self.scriptsAdded = scriptsAdded
        self.versionsAdded = versionsAdded
        self.sessionsAdded = sessionsAdded
        self.recordsAdded = recordsAdded
        self.alreadyPresent = alreadyPresent
    }

    /// No se agregó nada nuevo.
    public var isEmpty: Bool { scriptsAdded + versionsAdded + sessionsAdded + recordsAdded == 0 }
}

/// Mezcla datos de dos lados por id (UUIDv7, `docs/data/DATA.md` §1.6). Lo usan "Restaurar" (LBK-038) y la
/// sincronización con iCloud (LBK-039).
///
/// Reglas deterministas (las mismas en restaurar y en sincronizar); en un empate se queda el lado de aquí:
/// - **Hechos** (`Record`): inmutables, así que mezclar es unir; un id repetido se queda una sola vez.
/// - **`Script`** (lo único que cambia es título, fecha y versión actual): gana el que apunta a la versión más
///   nueva, es decir el `currentVersionID` mayor (UUIDv7 ordena por tiempo). Si empatan, se queda el de aquí.
/// - **`Session`** (cambia su estado y su cierre): gana la que ya se cerró (`endedAt`); si las dos se cerraron,
///   la que se cerró después. Si empatan, se queda la de aquí.
public enum RecordMerger {
    /// Si `incoming` debe reemplazar a `local` (mismo id).
    public static func prefers(_ incoming: Script, over local: Script) -> Bool {
        incoming.currentVersionID.uuidString.lowercased() > local.currentVersionID.uuidString.lowercased()
    }

    /// Si `incoming` debe reemplazar a `local` (mismo id).
    public static func prefers(_ incoming: Session, over local: Session) -> Bool {
        switch (incoming.endedAt, local.endedAt) {
        case (.some(let a), .some(let b)): a > b
        case (.some, .none): true
        default: false
        }
    }

    /// Hechos sin repetir, en el orden en que llegaron (gana la primera aparición).
    public static func deduplicated(_ records: [Record]) -> [Record] {
        var seen: Set<UUID> = []
        return records.filter { seen.insert($0.id).inserted }
    }

    /// Une dos respaldos sin store (lo que hace falta para mezclar cambios de iCloud).
    public static func union(_ local: BackupArchive, _ incoming: BackupArchive) -> BackupArchive {
        BackupArchive(createdAt: max(local.createdAt, incoming.createdAt),
                      scripts: mergeByID(local.scripts + incoming.scripts, prefers: prefers),
                      sessions: mergeByID(local.sessions + incoming.sessions, prefers: prefers),
                      records: deduplicated(local.records + incoming.records))
    }

    /// Una entrada por id, en el orden de su primera aparición; una posterior la reemplaza solo si `prefers`.
    static func mergeByID<T: Identifiable>(_ items: [T], prefers: (T, T) -> Bool) -> [T] where T.ID == UUID {
        var order: [UUID] = []
        var byID: [UUID: T] = [:]
        for item in items {
            if let existing = byID[item.id] {
                if prefers(item, existing) { byID[item.id] = item }
            } else {
                byID[item.id] = item
                order.append(item.id)
            }
        }
        return order.compactMap { byID[$0] }
    }

    /// Restaura `archive` sobre lo que ya hay en `store`: solo agrega lo que falta y aplica las reglas de arriba a
    /// guiones y sesiones que ya existen. Restaurar dos veces no cambia nada la segunda vez.
    public static func restore(_ archive: BackupArchive, into store: any EventStore) async throws -> RestoreSummary {
        let existingScripts = Dictionary(try await store.scripts().map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let existingSessions = Dictionary(try await store.sessions(scriptID: nil).map { ($0.id, $0) },
                                          uniquingKeysWith: { a, _ in a })
        var existingFacts: Set<UUID> = []
        for script in existingScripts.values {
            for version in try await store.versions(scriptID: script.id) { existingFacts.insert(version.id) }
        }
        for session in existingSessions.values {
            for record in try await store.records(sessionID: session.id) { existingFacts.insert(record.id) }
        }
        // Hechos ya guardados de guiones o sesiones del respaldo que todavía no están (una restauración cortada).
        for script in archive.scripts where existingScripts[script.id] == nil {
            for version in try await store.versions(scriptID: script.id) { existingFacts.insert(version.id) }
        }
        for session in archive.sessions where existingSessions[session.id] == nil {
            for record in try await store.records(sessionID: session.id) { existingFacts.insert(record.id) }
        }

        var summary = RestoreSummary()
        for record in deduplicated(archive.records) {
            if existingFacts.contains(record.id) {
                summary.alreadyPresent += 1
                continue
            }
            try await store.append(record)
            if case .scriptVersion = record { summary.versionsAdded += 1 } else { summary.recordsAdded += 1 }
        }
        for script in mergeByID(archive.scripts, prefers: prefers) {
            if let local = existingScripts[script.id] {
                summary.alreadyPresent += 1
                if prefers(script, over: local) { try await store.upsert(script) }
            } else {
                try await store.upsert(script)
                summary.scriptsAdded += 1
            }
        }
        for session in mergeByID(archive.sessions, prefers: prefers) {
            if let local = existingSessions[session.id] {
                summary.alreadyPresent += 1
                if prefers(session, over: local) { try await store.upsert(session) }
            } else {
                try await store.upsert(session)
                summary.sessionsAdded += 1
            }
        }
        return summary
    }
}
