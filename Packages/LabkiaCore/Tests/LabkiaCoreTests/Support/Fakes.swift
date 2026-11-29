import Foundation
@testable import LabkiaCore

/// El reloj de las pruebas: solo avanza cuando se le pide (vive en el paquete como `ManualClock`
/// porque `Replay` y el modo demostración también lo usan).
typealias FakeClock = ManualClock

/// Micrófono falso: entrega los niveles que se le den.
struct FakeAudioInput: AudioInput {
    let frames: [AudioFrame]

    func start() async throws -> AsyncStream<AudioFrame> {
        AsyncStream { continuation in
            for frame in frames { continuation.yield(frame) }
            continuation.finish()
        }
    }

    func stop() async {}
}

/// Reconocedor falso: entrega las palabras que se le den, o no está disponible.
struct FakeSpeechRecognizer: SpeechRecognizing {
    let words: [RecognizedWord]
    var available = true

    func isAvailable() async -> Bool { available }

    func start() async throws -> AsyncStream<RecognizedWord> {
        AsyncStream { continuation in
            for word in words { continuation.yield(word) }
            continuation.finish()
        }
    }

    func stop() async {}
}

/// Voz de pistas falsa: registra qué se le pidió decir, cancelar y preparar.
actor FakeCueSpeaker: CueSpeaking {
    private(set) var played: [Cue] = []
    private(set) var cancelCount = 0
    private(set) var prepared: [CueAudioRequest] = []

    func prepare(_ requests: [CueAudioRequest]) async throws -> [SegmentAudio] {
        prepared += requests
        return requests.map { request in
            SegmentAudio(segmentStableID: request.segmentStableID,
                         fileName: "\(request.segmentStableID).caf",
                         wordStartTimes: request.words.indices.map { Double($0) * 0.4 })
        }
    }

    func play(_ cue: Cue) async { played.append(cue) }
    func cancel() async { cancelCount += 1 }
}

/// Lee archivos de `Fixtures/` relativos a este archivo, sin depender del directorio de trabajo.
enum FixtureLoader {
    static let fixturesDirectory: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()   // …/Tests/LabkiaCoreTests/Support
        .deletingLastPathComponent()   // …/Tests/LabkiaCoreTests
        .deletingLastPathComponent()   // …/Packages/LabkiaCore/Tests
        .deletingLastPathComponent()   // …/Packages/LabkiaCore
        .deletingLastPathComponent()   // …/Packages
        .deletingLastPathComponent()   // raíz del repositorio
        .appendingPathComponent("Fixtures")

    static func url(_ relativePath: String) -> URL {
        fixturesDirectory.appendingPathComponent(relativePath)
    }

    static func text(_ relativePath: String) throws -> String {
        try String(contentsOf: url(relativePath), encoding: .utf8)
    }

    static func timeline(_ relativePath: String) throws -> Timeline {
        try JSONDecoder().decode(Timeline.self, from: Data(contentsOf: url(relativePath)))
    }

    static func pitchTimeline() throws -> Timeline {
        try timeline("timelines/pitch-labkia-dos-trabas.json")
    }
}

/// Construye sesiones de prueba con valores razonables.
enum SessionBuilder {
    static func session(id: UUID = UUID(), scriptID: UUID = UUID(), startedAt: Date,
                        mode: SessionMode = .ensayo, status: SessionStatus = .completa,
                        timeZoneID: String = "America/Mexico_City") -> Session {
        Session(id: id, scriptID: scriptID, scriptVersionID: UUID(), mode: mode, startedAt: startedAt,
                timeZoneID: timeZoneID, endedAt: startedAt.addingTimeInterval(180), status: status)
    }

    static func cue(sessionID: UUID, segment: Int, word: Int, level: CueLevel = .corta,
                    trigger: CueTrigger = .silencio, t: Double = 10) -> CueEvent {
        CueEvent(id: UUID(), sessionID: sessionID, t: t, segmentStableID: "seg-\(segment)", segmentIndex: segment,
                 wordIndex: word, trigger: trigger, silenceBefore: 1.2, maxLevel: level, resumed: true,
                 secondsToResume: 0.8)
    }
}
