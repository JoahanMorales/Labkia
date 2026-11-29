import Foundation
import SwiftData

// Esquema de almacenamiento (docs/data/DATA.md). Reglas para que la sincronización con iCloud (LBK-039) funcione
// sin migrar nada: todo atributo opcional o con valor por defecto, sin @Attribute(.unique) (la unicidad se garantiza
// por id al agregar), sin relaciones. Cambios futuros: solo agregar campos, nunca renombrar ni cambiar tipos.
// Los hechos se guardan como JSON (`payload`) del contrato de LabkiaCore, que decodifica de forma tolerante.

enum LabkiaSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [StoredFact.self, StoredScript.self, StoredSession.self, StoredCache.self] }

    /// Un hecho inmutable (`Record`): versión de guion, contexto, bloque del flujo, pista, etiqueta o candidato.
    @Model final class StoredFact {
        var id: UUID = UUID()
        var kind: String = ""
        var sessionID: UUID?
        var scriptID: UUID?
        var createdAt: Date = Date.distantPast
        var schemaVersion: Int = 1
        @Attribute(.externalStorage) var payload: Data?

        init(id: UUID, kind: String, sessionID: UUID?, scriptID: UUID?, createdAt: Date, schemaVersion: Int, payload: Data) {
            self.id = id
            self.kind = kind
            self.sessionID = sessionID
            self.scriptID = scriptID
            self.createdAt = createdAt
            self.schemaVersion = schemaVersion
            self.payload = payload
        }
    }

    /// Un guion (se actualiza: título, fecha de presentación, versión actual).
    @Model final class StoredScript {
        var id: UUID = UUID()
        var createdAt: Date = Date.distantPast
        var payload: Data?

        init(id: UUID, createdAt: Date, payload: Data) {
            self.id = id
            self.createdAt = createdAt
            self.payload = payload
        }
    }

    /// Una sesión (se actualiza: estado y cierre).
    @Model final class StoredSession {
        var id: UUID = UUID()
        var scriptID: UUID?
        var startedAt: Date = Date.distantPast
        var status: String = ""
        var payload: Data?

        init(id: UUID, scriptID: UUID?, startedAt: Date, status: String, payload: Data) {
            self.id = id
            self.scriptID = scriptID
            self.startedAt = startedAt
            self.status = status
            self.payload = payload
        }
    }

    /// Cachés derivadas (TroubleMap, UserBaseline): se pueden borrar y reconstruir desde los hechos.
    @Model final class StoredCache {
        var key: String = ""
        var updatedAt: Date = Date.distantPast
        var payload: Data?

        init(key: String, updatedAt: Date, payload: Data) {
            self.key = key
            self.updatedAt = updatedAt
            self.payload = payload
        }
    }
}

typealias StoredFact = LabkiaSchemaV1.StoredFact
typealias StoredScript = LabkiaSchemaV1.StoredScript
typealias StoredSession = LabkiaSchemaV1.StoredSession
typealias StoredCache = LabkiaSchemaV1.StoredCache

/// Migraciones: vacío en v1, listo para crecer sin perder historial.
enum LabkiaMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [LabkiaSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

/// Dónde viven los datos (docs/data/DATA.md §3).
enum LabkiaStorage {
    /// El store en Application Support: entra al respaldo del iPhone (iCloud Backup o Finder).
    static var defaultStoreURL: URL {
        URL.applicationSupportDirectory.appending(path: "Labkia", directoryHint: .isDirectory)
            .appending(path: "Labkia.store")
    }

    /// Los audios de las pistas van en Caches: se regeneran desde el guion y no ocupan el respaldo.
    static var cueAudioDirectory: URL {
        URL.cachesDirectory.appending(path: "Labkia/cues", directoryHint: .isDirectory)
    }

    /// El contenedor de SwiftData. Sin iCloud hasta LBK-039 (`cloudKitDatabase: .none`).
    static func container(at url: URL? = nil, inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(versionedSchema: LabkiaSchemaV1.self)
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        } else {
            let storeURL = url ?? defaultStoreURL
            try FileManager.default.createDirectory(at: storeURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        }
        return try ModelContainer(for: schema, migrationPlan: LabkiaMigrationPlan.self, configurations: [configuration])
    }
}
