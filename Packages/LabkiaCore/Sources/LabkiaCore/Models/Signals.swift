import Foundation

/// Nivel de audio de un bloque de 20 ms. No es audio: no se puede escuchar (`docs/data/DATA.md` §2).
public struct AudioFrame: Codable, Sendable, Equatable {
    /// Segundos desde el inicio de la sesión (inicio del bloque).
    public var t: Double
    public var rms: Double
    public var peak: Double?

    public init(t: Double, rms: Double, peak: Double? = nil) {
        self.t = t
        self.rms = rms
        self.peak = peak
    }
}

/// Una palabra que entregó el reconocedor. Llega tarde: `spokenAt` es cuándo se dijo y
/// `receivedAt` cuándo llegó (IDEA §5.1). Las provisionales se reemplazan por las finales.
public struct RecognizedWord: Codable, Sendable, Equatable {
    public var text: String
    public var isFinal: Bool
    public var spokenAt: Double
    public var receivedAt: Double

    public init(text: String, isFinal: Bool, spokenAt: Double, receivedAt: Double) {
        self.text = text
        self.isFinal = isFinal
        self.spokenAt = spokenAt
        self.receivedAt = receivedAt
    }
}

/// Qué tipo de pausa sería un silencio en la posición actual (decide el umbral, IDEA §5.3).
public enum PauseContext: String, Codable, Sendable {
    case midSentence, naturalPause, sentenceEnd
}

/// Dónde va el usuario en el guion (IDEA §6).
public struct AlignmentState: Codable, Sendable, Equatable {
    public var segmentIndex: Int
    /// Siguiente palabra que el usuario no ha dicho.
    public var wordIndex: Int
    /// De 0 a 1.
    public var confidence: Double
    public var secondsWithoutAdvance: Double
    /// Muletillas o repeticiones desde el último avance (las usa el atasco).
    public var fillersSinceAdvance: Int
    public var pauseContext: PauseContext

    public init(segmentIndex: Int = 0, wordIndex: Int = 0, confidence: Double = 0, secondsWithoutAdvance: Double = 0,
                fillersSinceAdvance: Int = 0, pauseContext: PauseContext = .sentenceEnd) {
        self.segmentIndex = segmentIndex
        self.wordIndex = wordIndex
        self.confidence = confidence
        self.secondsWithoutAdvance = secondsWithoutAdvance
        self.fillersSinceAdvance = fillersSinceAdvance
        self.pauseContext = pauseContext
    }
}

/// Lo que decidió el detector en un momento: dar pista o no, y por qué (IDEA §5.3).
public struct DoubtDecision: Codable, Sendable, Equatable {
    public var t: Double
    public var shouldCue: Bool
    public var level: CueLevel?
    public var trigger: CueTrigger?
    /// Frase legible: "1.3 s callado a media oración".
    public var reason: String
    public var measuredSilence: Double
    public var threshold: Double
    public var anticipated: Bool

    public init(t: Double, shouldCue: Bool, level: CueLevel? = nil, trigger: CueTrigger? = nil, reason: String,
                measuredSilence: Double, threshold: Double, anticipated: Bool = false) {
        self.t = t
        self.shouldCue = shouldCue
        self.level = level
        self.trigger = trigger
        self.reason = reason
        self.measuredSilence = measuredSilence
        self.threshold = threshold
        self.anticipated = anticipated
    }
}
