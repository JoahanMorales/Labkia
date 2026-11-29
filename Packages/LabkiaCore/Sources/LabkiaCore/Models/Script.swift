import Foundation

/// Un guion del usuario. Su texto vive en versiones inmutables (`ScriptVersion`): editar crea una nueva.
public struct Script: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var title: String
    public var createdAt: Date
    public var presentationDate: Date?
    public var currentVersionID: UUID
    public var schemaVersion: Int

    public init(id: UUID, title: String, createdAt: Date, presentationDate: Date? = nil,
                currentVersionID: UUID, schemaVersion: Int = currentSchemaVersion) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.presentationDate = presentationDate
        self.currentVersionID = currentVersionID
        self.schemaVersion = schemaVersion
    }
}

/// Una versión del texto de un guion, con sus oraciones. Nunca se reescribe.
public struct ScriptVersion: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var scriptID: UUID
    public var text: String
    public var segments: [Segment]
    public var createdAt: Date
    public var schemaVersion: Int

    public init(id: UUID, scriptID: UUID, text: String, segments: [Segment], createdAt: Date,
                schemaVersion: Int = currentSchemaVersion) {
        self.id = id
        self.scriptID = scriptID
        self.text = text
        self.segments = segments
        self.createdAt = createdAt
        self.schemaVersion = schemaVersion
    }
}

/// Una oración del guion (IDEA §6). `stableID` sale del texto normalizado y su número de aparición,
/// así una oración que no cambió conserva su historial al editar el guion.
public struct Segment: Codable, Sendable, Equatable, Hashable {
    /// Posición en la versión del guion, desde 0 (la interfaz numera desde 1).
    public var index: Int
    public var stableID: String
    public var text: String
    /// Palabras normalizadas: minúsculas, sin acentos ni puntuación.
    public var words: [String]
    /// Índices de palabra tras los que hay una pausa natural (coma, punto y coma, dos puntos).
    public var pausePoints: [Int]
    public var isSectionStart: Bool

    public init(index: Int, stableID: String, text: String, words: [String], pausePoints: [Int] = [],
                isSectionStart: Bool = false) {
        self.index = index
        self.stableID = stableID
        self.text = text
        self.words = words
        self.pausePoints = pausePoints
        self.isSectionStart = isSectionStart
    }
}
