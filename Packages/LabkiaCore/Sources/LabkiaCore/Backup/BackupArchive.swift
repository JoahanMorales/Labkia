import Foundation

/// Un respaldo con todos los datos del usuario (`docs/data/DATA.md` §3.3): guiones, sesiones y todos los hechos.
/// Lo derivado (`TroubleMap`, resúmenes, cachés) no va: se recalcula desde los hechos.
///
/// El archivo es JSON. Fechas con la estrategia por defecto de `JSONEncoder` (segundos desde 2001 como `Double`,
/// sin perder fracciones de segundo) y los hechos con la forma sintetizada de `Record` (`{"cueEvent":{"_0":{…}}}`).
/// Ambas quedan congeladas: el formato 1 de `BackupTests.formatV1` se tiene que seguir abriendo siempre.
public struct BackupArchive: Codable, Sendable, Equatable {
    /// Versión del formato del archivo. Solo crece; un archivo de una versión anterior siempre se abre.
    public static let currentFormatVersion = 1

    public var formatVersion: Int
    /// `currentSchemaVersion` de la app que lo escribió.
    public var schemaVersion: Int
    public var createdAt: Date
    public var scripts: [Script]
    public var sessions: [Session]
    /// Versiones de guion y todos los hechos de las sesiones.
    public var records: [Record]

    public init(formatVersion: Int = BackupArchive.currentFormatVersion, schemaVersion: Int = currentSchemaVersion,
                createdAt: Date, scripts: [Script] = [], sessions: [Session] = [], records: [Record] = []) {
        self.formatVersion = formatVersion
        self.schemaVersion = schemaVersion
        self.createdAt = createdAt
        self.scripts = scripts
        self.sessions = sessions
        self.records = records
    }

    private enum CodingKeys: String, CodingKey {
        case formatVersion, schemaVersion, createdAt, scripts, sessions, records
    }

    /// Tolerante con archivos viejos: lo que falte (colecciones, `schemaVersion`) toma su valor vacío o 1, y los
    /// campos que esta versión no conoce se ignoran.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        formatVersion = try container.decode(Int.self, forKey: .formatVersion)
        schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        scripts = try container.decodeIfPresent([Script].self, forKey: .scripts) ?? []
        sessions = try container.decodeIfPresent([Session].self, forKey: .sessions) ?? []
        records = try container.decodeIfPresent([Record].self, forKey: .records) ?? []
    }

    /// Junta todo lo que hay en `store`: cada guion con todas sus versiones y cada sesión con todos sus hechos.
    /// Un hecho cuya sesión nunca se guardó no se alcanza por la API de `EventStore` y no entra.
    public static func export(from store: any EventStore, at date: Date) async throws -> BackupArchive {
        let scripts = try await store.scripts()
        let sessions = try await store.sessions(scriptID: nil)
        var records: [Record] = []
        for script in scripts {
            records += try await store.versions(scriptID: script.id).map(Record.scriptVersion)
        }
        for session in sessions {
            records += try await store.records(sessionID: session.id)
        }
        return BackupArchive(createdAt: date, scripts: scripts, sessions: sessions, records: records)
    }

    public func encoded() throws -> Data { try Self.encoder.encode(self) }

    /// Abre un respaldo de esta versión o de una anterior.
    public static func decode(_ data: Data) throws -> BackupArchive {
        let header: Header
        do {
            header = try decoder.decode(Header.self, from: data)
        } catch {
            throw BackupError.notABackup
        }
        guard header.formatVersion <= currentFormatVersion else {
            throw BackupError.newerFormat(found: header.formatVersion, supported: currentFormatVersion)
        }
        do {
            return try decoder.decode(BackupArchive.self, from: data)
        } catch {
            throw BackupError.damaged(String(describing: error))
        }
    }

    /// Nombre sugerido del archivo: `Labkia-respaldo-2026-11-29.json`.
    public static func suggestedFileName(at date: Date) -> String {
        let day = date.formatted(.iso8601.year().month().day())
        return "Labkia-respaldo-\(day).json"
    }

    private struct Header: Decodable {
        var formatVersion: Int
        var createdAt: Date
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }

    private static var decoder: JSONDecoder { JSONDecoder() }
}

public enum BackupError: Error, Equatable, Sendable {
    /// El archivo no es un respaldo de Labkia.
    case notABackup
    /// El respaldo viene de una versión más nueva de la app.
    case newerFormat(found: Int, supported: Int)
    /// Parece un respaldo pero algo no se pudo leer.
    case damaged(String)
}
