import Foundation

/// Una pista de la sesión exportada, con su etiqueta más reciente.
public struct ExportedCue: Codable, Sendable, Equatable {
    public var t: Double
    public var segment: Int
    public var segmentStableID: String
    public var word: Int
    public var trigger: CueTrigger
    public var silenceBefore: Double
    public var maxLevel: CueLevel
    public var anticipated: Bool
    public var resumed: Bool
    public var secondsToResume: Double?
    public var label: CueLabel?
    public var labelSource: CueLabelSource?
}

/// Una sesión lista para compartir con el equipo (`docs/data/DATA.md` §3.4).
public struct ExportedTimeline: Codable, Sendable, Equatable {
    public static let format = "labkia-timeline-export"
    public static let currentVersion = 1

    public var format: String
    public var version: Int
    public var exportID: UUID
    public var engineVersion: String
    public var detectorConfig: DetectorConfig
    public var mode: SessionMode
    public var status: SessionStatus
    public var offScriptMark: String
    public var segments: [Segment]
    public var cues: [ExportedCue]
    public var timeline: Timeline
}

public enum ExportError: Error, Equatable {
    case consentRequired
    case sessionNotFound
    case notExportable
    case missingContext
    case missingScriptVersion
    case decisionsWouldChange
}

public enum TimelineExporter {
    public static func exportableSessions(store: any EventStore) async throws -> [Session] {
        try await store.sessions(scriptID: nil)
    }

    public static func redact(_ timeline: Timeline, segments: [Segment]) -> (timeline: Timeline, mark: String) {
        (timeline, "")
    }

    public static func export(sessionID: UUID, store: any EventStore, consent: Bool, segments: [Segment]? = nil,
                              exportID: UUID = UUID()) async throws -> ExportedTimeline {
        let timeline = try await SessionJournal.timeline(for: sessionID, store: store)
        return ExportedTimeline(format: ExportedTimeline.format, version: ExportedTimeline.currentVersion,
                                exportID: exportID, engineVersion: "", detectorConfig: .v0, mode: .ensayo,
                                status: .completa, offScriptMark: "", segments: segments ?? [], cues: [],
                                timeline: timeline)
    }

    public static func encode(_ export: ExportedTimeline) throws -> Data {
        try JSONEncoder().encode(export)
    }
}
