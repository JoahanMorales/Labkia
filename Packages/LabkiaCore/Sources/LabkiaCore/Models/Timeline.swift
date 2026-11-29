import Foundation

/// Una línea de tiempo grabada o simulada (IDEA §6, `Fixtures/README.md`). La usan las pruebas,
/// `labkia-eval` y el modo demostración.
public struct Timeline: Codable, Sendable, Equatable {
    public var name: String
    public var description: String?
    public var script: String?
    public var frameSeconds: Double?
    public var segments: Int?
    public var sectionStarts: [Int]?
    public var marks: [TimelineMark]?
    public var expected: [ExpectedCue]
    /// Sesiones previas, para probar la capa 2.
    public var history: [TimelineHistory]?
    /// Ordenados por `t`, el momento en que cada evento llega al núcleo.
    public var events: [TimelineEvent]

    public init(name: String, description: String? = nil, script: String? = nil, frameSeconds: Double? = nil,
                segments: Int? = nil, sectionStarts: [Int]? = nil, marks: [TimelineMark]? = nil,
                expected: [ExpectedCue], history: [TimelineHistory]? = nil, events: [TimelineEvent]) {
        self.name = name
        self.description = description
        self.script = script
        self.frameSeconds = frameSeconds
        self.segments = segments
        self.sectionStarts = sectionStarts
        self.marks = marks
        self.expected = expected
        self.history = history
        self.events = events
    }

    enum CodingKeys: String, CodingKey {
        case name, description, script, segments, marks, expected, history, events
        case frameSeconds = "frame_seconds"
        case sectionStarts = "section_starts"
    }
}

/// Una pista que la línea de tiempo espera.
public struct ExpectedCue: Codable, Sendable, Equatable {
    public var segment: Int
    public var word: Int
    public var level: CueLevel
    public var trigger: CueTrigger
    public var afterSilence: Double

    public init(segment: Int, word: Int, level: CueLevel, trigger: CueTrigger, afterSilence: Double) {
        self.segment = segment
        self.word = word
        self.level = level
        self.trigger = trigger
        self.afterSilence = afterSilence
    }

    enum CodingKeys: String, CodingKey {
        case segment, word, level, trigger
        case afterSilence = "after_silence"
    }
}

/// Un silencio importante para las pruebas (no es entrada del motor).
public struct TimelineMark: Codable, Sendable, Equatable {
    public var kind: String
    public var segment: Int
    public var word: Int
    public var start: Double
    public var duration: Double
    public var expectCue: Bool
    public var medianPauseBefore: Double?
    public var pausesCounted: Int?

    public init(kind: String, segment: Int, word: Int, start: Double, duration: Double, expectCue: Bool,
                medianPauseBefore: Double? = nil, pausesCounted: Int? = nil) {
        self.kind = kind
        self.segment = segment
        self.word = word
        self.start = start
        self.duration = duration
        self.expectCue = expectCue
        self.medianPauseBefore = medianPauseBefore
        self.pausesCounted = pausesCounted
    }

    enum CodingKeys: String, CodingKey {
        case kind, segment, word, start, duration
        case expectCue = "expect_cue"
        case medianPauseBefore = "median_pause_before"
        case pausesCounted = "pauses_counted"
    }
}

/// Una sesión previa resumida: dónde se trabó y qué escalón necesitó.
public struct TimelineHistory: Codable, Sendable, Equatable {
    public var daysAgo: Int
    public var cues: [ExpectedCue]

    public init(daysAgo: Int, cues: [ExpectedCue]) {
        self.daysAgo = daysAgo
        self.cues = cues
    }

    enum CodingKeys: String, CodingKey {
        case cues
        case daysAgo = "days_ago"
    }
}

/// Un evento de la línea de tiempo: un nivel de audio o una palabra reconocida.
public enum TimelineEvent: Codable, Sendable, Equatable {
    case level(AudioFrame)
    case word(RecognizedWord)

    /// Cuándo llega al núcleo.
    public var t: Double {
        switch self {
        case .level(let frame): frame.t
        case .word(let word): word.receivedAt
        }
    }

    enum CodingKeys: String, CodingKey {
        case t, type, rms, peak, text, final
        case spokenAt = "spoken_at"
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let t = try c.decode(Double.self, forKey: .t)
        switch try c.decode(String.self, forKey: .type) {
        case "level":
            self = .level(AudioFrame(t: t, rms: try c.decode(Double.self, forKey: .rms),
                                     peak: try c.decodeIfPresent(Double.self, forKey: .peak)))
        case "word":
            self = .word(RecognizedWord(text: try c.decode(String.self, forKey: .text),
                                        isFinal: try c.decode(Bool.self, forKey: .final),
                                        spokenAt: try c.decode(Double.self, forKey: .spokenAt),
                                        receivedAt: t))
        case let other:
            throw DecodingError.dataCorruptedError(forKey: .type, in: c,
                                                   debugDescription: "Tipo de evento desconocido: \(other)")
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .level(let frame):
            try c.encode(frame.t, forKey: .t)
            try c.encode("level", forKey: .type)
            try c.encode(frame.rms, forKey: .rms)
            try c.encodeIfPresent(frame.peak, forKey: .peak)
        case .word(let word):
            try c.encode(word.receivedAt, forKey: .t)
            try c.encode("word", forKey: .type)
            try c.encode(word.text, forKey: .text)
            try c.encode(word.isFinal, forKey: .final)
            try c.encode(word.spokenAt, forKey: .spokenAt)
        }
    }
}
