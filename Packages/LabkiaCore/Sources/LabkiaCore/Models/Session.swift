import Foundation

public enum SessionMode: String, Codable, Sendable {
    case ensayo, loDificil, calentamiento, ensayoGeneral, demostracion
}

public enum SessionStatus: String, Codable, Sendable {
    case enCurso, completa, interrumpida, recuperada
}

/// Una sesión de ensayo. Es el único registro de sesión que se actualiza (estado y cierre); todo lo
/// que pasó dentro son hechos inmutables (`Record`), ver `docs/data/DATA.md` §1.2.
public struct Session: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var scriptID: UUID
    public var scriptVersionID: UUID
    public var mode: SessionMode
    public var planID: UUID?
    public var startedAt: Date
    /// Zona horaria del usuario al empezar (para "días distintos").
    public var timeZoneID: String
    public var endedAt: Date?
    public var status: SessionStatus
    public var wordsPerMinute: Double?
    public var fillerCount: Int
    /// Fracción del guion (o del plan) recorrida, de 0 a 1.
    public var completion: Double?
    public var schemaVersion: Int

    public init(id: UUID, scriptID: UUID, scriptVersionID: UUID, mode: SessionMode = .ensayo, planID: UUID? = nil,
                startedAt: Date, timeZoneID: String, endedAt: Date? = nil, status: SessionStatus = .enCurso,
                wordsPerMinute: Double? = nil, fillerCount: Int = 0, completion: Double? = nil,
                schemaVersion: Int = currentSchemaVersion) {
        self.id = id
        self.scriptID = scriptID
        self.scriptVersionID = scriptVersionID
        self.mode = mode
        self.planID = planID
        self.startedAt = startedAt
        self.timeZoneID = timeZoneID
        self.endedAt = endedAt
        self.status = status
        self.wordsPerMinute = wordsPerMinute
        self.fillerCount = fillerCount
        self.completion = completion
        self.schemaVersion = schemaVersion
    }
}

/// Qué reconocedor se usó.
public struct RecognizerInfo: Codable, Sendable, Equatable {
    public var api: String
    public var locale: String
    public var onDevice: Bool

    public init(api: String, locale: String, onDevice: Bool) {
        self.api = api
        self.locale = locale
        self.onDevice = onDevice
    }
}

/// Todo lo necesario para reproducir una sesión con el mismo resultado (`docs/data/DATA.md` §1.5).
public struct SessionContext: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var sessionID: UUID
    public var appVersion: String
    public var engineVersion: String
    public var detectorConfig: DetectorConfig
    public var deviceModel: String
    public var osVersion: String
    /// "integrado", "cable", "bluetooth" o "ninguno" (demostración).
    public var audioRoute: String
    public var recognizer: RecognizerInfo?
    public var schemaVersion: Int

    public init(id: UUID, sessionID: UUID, appVersion: String, engineVersion: String, detectorConfig: DetectorConfig,
                deviceModel: String, osVersion: String, audioRoute: String, recognizer: RecognizerInfo?,
                schemaVersion: Int = currentSchemaVersion) {
        self.id = id
        self.sessionID = sessionID
        self.appVersion = appVersion
        self.engineVersion = engineVersion
        self.detectorConfig = detectorConfig
        self.deviceModel = deviceModel
        self.osVersion = osVersion
        self.audioRoute = audioRoute
        self.recognizer = recognizer
        self.schemaVersion = schemaVersion
    }
}

/// Un tramo del flujo de la sesión (2 s): niveles y palabras. Inmutable.
public struct StreamChunk: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var sessionID: UUID
    public var sequence: Int
    public var frames: [AudioFrame]
    public var words: [RecognizedWord]
    public var schemaVersion: Int

    public init(id: UUID, sessionID: UUID, sequence: Int, frames: [AudioFrame], words: [RecognizedWord],
                schemaVersion: Int = currentSchemaVersion) {
        self.id = id
        self.sessionID = sessionID
        self.sequence = sequence
        self.frames = frames
        self.words = words
        self.schemaVersion = schemaVersion
    }
}

/// Una traba con pista. Inmutable; las etiquetas van en `CueLabelEvent`.
public struct CueEvent: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var sessionID: UUID
    public var t: Double
    public var segmentStableID: String
    public var segmentIndex: Int
    public var wordIndex: Int
    public var trigger: CueTrigger
    public var silenceBefore: Double
    public var maxLevel: CueLevel
    public var anticipated: Bool
    public var resumed: Bool
    public var secondsToResume: Double?
    public var schemaVersion: Int

    public init(id: UUID, sessionID: UUID, t: Double, segmentStableID: String, segmentIndex: Int, wordIndex: Int,
                trigger: CueTrigger, silenceBefore: Double, maxLevel: CueLevel, anticipated: Bool = false,
                resumed: Bool = false, secondsToResume: Double? = nil, schemaVersion: Int = currentSchemaVersion) {
        self.id = id
        self.sessionID = sessionID
        self.t = t
        self.segmentStableID = segmentStableID
        self.segmentIndex = segmentIndex
        self.wordIndex = wordIndex
        self.trigger = trigger
        self.silenceBefore = silenceBefore
        self.maxLevel = maxLevel
        self.anticipated = anticipated
        self.resumed = resumed
        self.secondsToResume = secondsToResume
        self.schemaVersion = schemaVersion
    }
}

/// Una etiqueta sobre una pista. Se agregan; gana la más reciente (`docs/data/DATA.md` §1.2).
public struct CueLabelEvent: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var cueEventID: UUID
    public var sessionID: UUID
    public var source: CueLabelSource
    public var label: CueLabel
    public var createdAt: Date
    public var schemaVersion: Int

    public init(id: UUID, cueEventID: UUID, sessionID: UUID, source: CueLabelSource, label: CueLabel,
                createdAt: Date, schemaVersion: Int = currentSchemaVersion) {
        self.id = id
        self.cueEventID = cueEventID
        self.sessionID = sessionID
        self.source = source
        self.label = label
        self.createdAt = createdAt
        self.schemaVersion = schemaVersion
    }
}

/// Cada momento candidato (silencio o atasco de más de 0.5 s), también cuando no hubo pista.
public struct CandidateDecision: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var sessionID: UUID
    public var segmentIndex: Int
    public var wordIndex: Int
    /// Señales con las que se decidió (las de la capa 3 cuando existan).
    public var signals: [String: Double]
    public var decision: DoubtDecision
    public var schemaVersion: Int

    public init(id: UUID, sessionID: UUID, segmentIndex: Int, wordIndex: Int, signals: [String: Double] = [:],
                decision: DoubtDecision, schemaVersion: Int = currentSchemaVersion) {
        self.id = id
        self.sessionID = sessionID
        self.segmentIndex = segmentIndex
        self.wordIndex = wordIndex
        self.signals = signals
        self.decision = decision
        self.schemaVersion = schemaVersion
    }
}

/// Los hechos inmutables que se guardan (`EventStore.append`).
public enum Record: Codable, Sendable, Equatable {
    case scriptVersion(ScriptVersion)
    case sessionContext(SessionContext)
    case streamChunk(StreamChunk)
    case cueEvent(CueEvent)
    case cueLabel(CueLabelEvent)
    case candidate(CandidateDecision)

    public var id: UUID {
        switch self {
        case .scriptVersion(let r): r.id
        case .sessionContext(let r): r.id
        case .streamChunk(let r): r.id
        case .cueEvent(let r): r.id
        case .cueLabel(let r): r.id
        case .candidate(let r): r.id
        }
    }

    /// La sesión a la que pertenece (nil para versiones de guion).
    public var sessionID: UUID? {
        switch self {
        case .scriptVersion: nil
        case .sessionContext(let r): r.sessionID
        case .streamChunk(let r): r.sessionID
        case .cueEvent(let r): r.sessionID
        case .cueLabel(let r): r.sessionID
        case .candidate(let r): r.sessionID
        }
    }
}
