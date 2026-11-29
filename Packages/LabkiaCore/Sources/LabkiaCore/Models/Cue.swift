import Foundation

/// Escalón de la escalera de pistas (IDEA §5.2).
public enum CueLevel: String, Codable, Sendable, CaseIterable, Comparable {
    case corta, media, larga

    public static func < (lhs: CueLevel, rhs: CueLevel) -> Bool {
        allCases.firstIndex(of: lhs)! < allCases.firstIndex(of: rhs)!
    }
}

/// Qué disparó una pista (IDEA §5.3 capa 1).
public enum CueTrigger: String, Codable, Sendable {
    case silencio, atasco
}

/// Si la pista hacía falta (IDEA §5.3 etiquetas).
public enum CueLabel: String, Codable, Sendable {
    case necesaria, sobraba, sinRespuesta
}

/// Quién puso la etiqueta.
public enum CueLabelSource: String, Codable, Sendable {
    case usuario, implicita
}

/// Una pista concreta: desde qué palabra y cuántas palabras decir.
public struct Cue: Codable, Sendable, Equatable {
    public var segmentStableID: String
    public var segmentIndex: Int
    public var startWord: Int
    public var wordCount: Int
    public var level: CueLevel
    public var text: String
    /// La dio antes de tiempo el prior de la capa 2 ("Pista anticipada").
    public var anticipated: Bool

    public init(segmentStableID: String, segmentIndex: Int, startWord: Int, wordCount: Int, level: CueLevel,
                text: String, anticipated: Bool = false) {
        self.segmentStableID = segmentStableID
        self.segmentIndex = segmentIndex
        self.startWord = startWord
        self.wordCount = wordCount
        self.level = level
        self.text = text
        self.anticipated = anticipated
    }
}

/// Lo que hay que pregenerar al guardar un guion: el audio de una oración y sus palabras.
public struct CueAudioRequest: Codable, Sendable, Equatable {
    public var segmentStableID: String
    public var text: String
    public var words: [String]

    public init(segmentStableID: String, text: String, words: [String]) {
        self.segmentStableID = segmentStableID
        self.text = text
        self.words = words
    }
}

/// El audio pregenerado de una oración, con el segundo en que empieza cada palabra.
public struct SegmentAudio: Codable, Sendable, Equatable {
    public var segmentStableID: String
    public var fileName: String
    public var wordStartTimes: [Double]

    public init(segmentStableID: String, fileName: String, wordStartTimes: [Double]) {
        self.segmentStableID = segmentStableID
        self.fileName = fileName
        self.wordStartTimes = wordStartTimes
    }
}

/// Ajuste de la capa 2 para una posición del guion (IDEA §5.3). El valor neutro no cambia nada.
public struct PositionPrior: Codable, Sendable, Equatable {
    /// Multiplica el umbral; 1 = sin cambio. Se acota con `DetectorConfig.priorMaxReduction`.
    public var thresholdFactor: Double
    /// Primer escalón en esta posición.
    public var startLevel: CueLevel

    public init(thresholdFactor: Double = 1, startLevel: CueLevel = .corta) {
        self.thresholdFactor = thresholdFactor
        self.startLevel = startLevel
    }

    public static let neutral = PositionPrior()

    public var isNeutral: Bool { thresholdFactor >= 1 && startLevel == .corta }

    /// El umbral en segundos tras aplicar el prior: nunca baja más de `priorMaxReduction`
    /// ni por debajo de `priorFloorSeconds` (salvo que el umbral base ya fuera menor).
    public func adjustedThreshold(_ base: Double, config: DetectorConfig) -> Double {
        if isNeutral { return base }
        let factor = max(thresholdFactor, 1 - config.priorMaxReduction)
        return max(base * factor, min(base, config.priorFloorSeconds))
    }
}
