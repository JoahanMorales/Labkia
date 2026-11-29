import Foundation

/// Cómo habla el usuario; caché derivada de sus sesiones (`docs/data/DATA.md` §1.3).
public struct UserBaseline: Codable, Sendable, Equatable {
    public var medianPause: Double?
    public var noiseFloor: Double?
    public var wordsPerMinute: Double?
    public var updatedAt: Date?

    public init(medianPause: Double? = nil, noiseFloor: Double? = nil, wordsPerMinute: Double? = nil,
                updatedAt: Date? = nil) {
        self.medianPause = medianPause
        self.noiseFloor = noiseFloor
        self.wordsPerMinute = wordsPerMinute
        self.updatedAt = updatedAt
    }
}

/// Un punto donde el usuario se traba, con olvido gradual (capa 2, IDEA §5.3). Caché derivada.
public struct TroubleSpot: Codable, Sendable, Equatable {
    public var scriptID: UUID
    public var segmentStableID: String
    public var wordIndex: Int
    public var decayedCount: Double
    public var typicalLevel: CueLevel
    public var typicalSecondsToResume: Double?
    public var lastSeen: Date

    public init(scriptID: UUID, segmentStableID: String, wordIndex: Int, decayedCount: Double, typicalLevel: CueLevel,
                typicalSecondsToResume: Double? = nil, lastSeen: Date) {
        self.scriptID = scriptID
        self.segmentStableID = segmentStableID
        self.wordIndex = wordIndex
        self.decayedCount = decayedCount
        self.typicalLevel = typicalLevel
        self.typicalSecondsToResume = typicalSecondsToResume
        self.lastSeen = lastSeen
    }
}

/// Un patrón detectado, con su frase lista para mostrar (IDEA §5.4).
public struct InsightPattern: Codable, Sendable, Equatable {
    public var kind: String
    public var message: String
    public var count: Int
    public var total: Int

    public init(kind: String, message: String, count: Int, total: Int) {
        self.kind = kind
        self.message = message
        self.count = count
        self.total = total
    }
}

public struct TrendPoint: Codable, Sendable, Equatable {
    public var sessionID: UUID
    public var date: Date
    public var cueCount: Int

    public init(sessionID: UUID, date: Date, cueCount: Int) {
        self.sessionID = sessionID
        self.date = date
        self.cueCount = cueCount
    }
}

public struct Readiness: Codable, Sendable, Equatable {
    public var masteredFraction: Double
    public var openSpots: Int
    public var lastGeneralRehearsal: Date?
    public var daysToPresentation: Int?

    public init(masteredFraction: Double, openSpots: Int, lastGeneralRehearsal: Date? = nil,
                daysToPresentation: Int? = nil) {
        self.masteredFraction = masteredFraction
        self.openSpots = openSpots
        self.lastGeneralRehearsal = lastGeneralRehearsal
        self.daysToPresentation = daysToPresentation
    }
}

/// El análisis entre sesiones (IDEA §5.4). Sin sesiones, `hasData` es falso: nunca ceros inventados.
public struct Insights: Codable, Sendable, Equatable {
    public var hasData: Bool
    public var troubleSpots: [TroubleSpot]
    public var patterns: [InsightPattern]
    public var trend: [TrendPoint]
    public var readiness: Readiness?

    public init(hasData: Bool, troubleSpots: [TroubleSpot] = [], patterns: [InsightPattern] = [],
                trend: [TrendPoint] = [], readiness: Readiness? = nil) {
        self.hasData = hasData
        self.troubleSpots = troubleSpots
        self.patterns = patterns
        self.trend = trend
        self.readiness = readiness
    }

    public static let empty = Insights(hasData: false)
}

public enum PracticeKind: String, Codable, Sendable {
    case loDificil, calentamiento, haciaLaFecha, ensayoGeneral
}

public struct PracticeItem: Codable, Sendable, Equatable {
    public var segmentIndex: Int
    public var segmentStableID: String
    public var wordIndex: Int?
    /// Oración anterior que se ensaya como contexto.
    public var contextSegmentIndex: Int?

    public init(segmentIndex: Int, segmentStableID: String, wordIndex: Int? = nil, contextSegmentIndex: Int? = nil) {
        self.segmentIndex = segmentIndex
        self.segmentStableID = segmentStableID
        self.wordIndex = wordIndex
        self.contextSegmentIndex = contextSegmentIndex
    }
}

/// Una sesión de práctica propuesta (IDEA §5.4).
public struct PracticePlan: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var kind: PracticeKind
    public var items: [PracticeItem]
    public var reason: String
    public var suggestedDate: Date?

    public init(id: UUID, kind: PracticeKind, items: [PracticeItem], reason: String, suggestedDate: Date? = nil) {
        self.id = id
        self.kind = kind
        self.items = items
        self.reason = reason
        self.suggestedDate = suggestedDate
    }
}

/// Pesos de la capa 3, leídos de `weights.json` (IDEA §5.3).
public struct ModelWeights: Codable, Sendable, Equatable {
    public var version: String
    public var threshold: Double
    public var weights: [String: Double]

    public init(version: String, threshold: Double, weights: [String: Double]) {
        self.version = version
        self.threshold = threshold
        self.weights = weights
    }
}
