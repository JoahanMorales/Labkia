import Foundation
import Testing
@testable import LabkiaCore

/// Respaldo y restauración (LBK-038, `docs/data/DATA.md` §3.3).
@Suite struct BackupTests {
    /// Un usuario con dos guiones (uno con dos versiones), dos sesiones y un hecho de cada tipo.
    struct Seeded {
        var store: InMemoryEventStore
        var scripts: [Script]
        var sessions: [Session]
        var records: [Record]
    }

    static func seeded(start: Date = Date(timeIntervalSince1970: 1_764_400_000)) async throws -> Seeded {
        var rng = SystemRandomNumberGenerator()
        func id(_ offset: Double) -> UUID { RecordID.make(at: start.addingTimeInterval(offset), using: &rng) }
        let store = InMemoryEventStore()

        let scriptA = id(0), scriptB = id(1)
        let a1 = ScriptVersion(id: id(2), scriptID: scriptA, text: "Hola. Somos Labkia.", segments: [
            Segment(index: 0, stableID: "hola-0", text: "Hola.", words: ["hola"], isSectionStart: true),
            Segment(index: 1, stableID: "somos labkia-0", text: "Somos Labkia.", words: ["somos", "labkia"]),
        ], createdAt: start.addingTimeInterval(2))
        let a2 = ScriptVersion(id: id(3), scriptID: scriptA, text: "Hola a todos.", segments: [
            Segment(index: 0, stableID: "hola a todos-0", text: "Hola a todos.", words: ["hola", "a", "todos"]),
        ], createdAt: start.addingTimeInterval(3))
        let b1 = ScriptVersion(id: id(4), scriptID: scriptB, text: "Gracias.", segments: [
            Segment(index: 0, stableID: "gracias-0", text: "Gracias.", words: ["gracias"]),
        ], createdAt: start.addingTimeInterval(4))
        let scripts = [
            Script(id: scriptA, title: "Pitch", createdAt: start, presentationDate: start.addingTimeInterval(86_400),
                   currentVersionID: a2.id),
            Script(id: scriptB, title: "Cierre", createdAt: start.addingTimeInterval(1), currentVersionID: b1.id),
        ]
        let s1 = Session(id: id(10), scriptID: scriptA, scriptVersionID: a2.id, startedAt: start.addingTimeInterval(10),
                         timeZoneID: "America/Mexico_City", endedAt: start.addingTimeInterval(190), status: .completa,
                         wordsPerMinute: 132.5, fillerCount: 2, completion: 1)
        let s2 = Session(id: id(200), scriptID: scriptB, scriptVersionID: b1.id, mode: .calentamiento,
                         startedAt: start.addingTimeInterval(200), timeZoneID: "America/Mexico_City",
                         status: .interrumpida)
        let context = SessionContext(id: id(11), sessionID: s1.id, appVersion: "0.1.0",
                                     engineVersion: LabkiaCore.engineVersion, detectorConfig: .v0, deviceModel: "iPhone",
                                     osVersion: "26.1", audioRoute: "integrado",
                                     recognizer: RecognizerInfo(api: "SpeechTranscriber", locale: "es-MX", onDevice: true))
        let chunk = StreamChunk(id: id(12), sessionID: s1.id, sequence: 0,
                                frames: [AudioFrame(t: 0, rms: 0.04, peak: 0.1), AudioFrame(t: 0.02, rms: 0.05)],
                                words: [RecognizedWord(text: "hola", isFinal: true, spokenAt: 0.3, receivedAt: 0.5)])
        let cue = CueEvent(id: id(13), sessionID: s1.id, t: 12.4, segmentStableID: "hola a todos-0", segmentIndex: 0,
                           wordIndex: 1, trigger: .silencio, silenceBefore: 1.4, maxLevel: .media, resumed: true,
                           secondsToResume: 0.9)
        let label = CueLabelEvent(id: id(14), cueEventID: cue.id, sessionID: s1.id, source: .usuario,
                                  label: .necesaria, createdAt: start.addingTimeInterval(195))
        let candidate = CandidateDecision(id: id(15), sessionID: s1.id, segmentIndex: 0, wordIndex: 2,
                                          signals: ["silence": 0.7],
                                          decision: DoubtDecision(t: 30, shouldCue: false, reason: "pausa natural",
                                                                  measuredSilence: 0.7, threshold: 1.2))
        let other = CueEvent(id: id(201), sessionID: s2.id, t: 3, segmentStableID: "gracias-0", segmentIndex: 0,
                             wordIndex: 0, trigger: .atasco, silenceBefore: 0.6, maxLevel: .corta)
        let records: [Record] = [.scriptVersion(a1), .scriptVersion(a2), .scriptVersion(b1), .sessionContext(context),
                                 .streamChunk(chunk), .cueEvent(cue), .cueLabel(label), .candidate(candidate),
                                 .cueEvent(other)]
        for script in scripts { try await store.upsert(script) }
        for session in [s1, s2] { try await store.upsert(session) }
        for record in records { try await store.append(record) }
        return Seeded(store: store, scripts: scripts, sessions: [s1, s2], records: records)
    }

    @Test func el_respaldo_incluye_todos_los_registros() async throws {
        let seeded = try await Self.seeded()
        let date = Date(timeIntervalSince1970: 1_764_500_000.123)
        let archive = try await BackupArchive.export(from: seeded.store, at: date)

        #expect(archive.formatVersion == BackupArchive.currentFormatVersion)
        #expect(archive.createdAt == date)
        #expect(Set(archive.scripts.map(\.id)) == Set(seeded.scripts.map(\.id)))
        #expect(Set(archive.sessions.map(\.id)) == Set(seeded.sessions.map(\.id)))
        #expect(Set(archive.records.map(\.id)) == Set(seeded.records.map(\.id)))
        #expect(archive.records.count == seeded.records.count)

        // Ida y vuelta por el archivo sin perder nada (fechas con fracciones de segundo incluidas).
        let reopened = try BackupArchive.decode(try archive.encoded())
        #expect(reopened == archive)
    }

    @Test func restaurar_dos_veces_no_duplica_nada() async throws {
        let seeded = try await Self.seeded()
        let archive = try await BackupArchive.export(from: seeded.store, at: Date())
        let target = InMemoryEventStore()

        let first = try await RecordMerger.restore(archive, into: target)
        #expect(first.scriptsAdded == 2)
        #expect(first.versionsAdded == 3)
        #expect(first.sessionsAdded == 2)
        #expect(first.recordsAdded == 6)
        #expect(first.alreadyPresent == 0)
        #expect(await target.factCount == 9)

        let second = try await RecordMerger.restore(archive, into: target)
        #expect(second.isEmpty)
        #expect(second.alreadyPresent == 13)
        #expect(await target.factCount == 9)
        #expect(await target.scripts().count == 2)
        #expect(await target.sessions(scriptID: nil).count == 2)

        // Restaurar sobre datos que ya tienen parte del respaldo y algo propio: solo agrega lo que falta.
        let partial = InMemoryEventStore()
        try await partial.upsert(seeded.scripts[0])
        try await partial.upsert(seeded.sessions[0])
        for record in seeded.records.prefix(4) { try await partial.append(record) }
        let own = CueEvent(id: UUID(), sessionID: seeded.sessions[0].id, t: 99, segmentStableID: "x", segmentIndex: 0,
                           wordIndex: 0, trigger: .silencio, silenceBefore: 1, maxLevel: .corta)
        try await partial.append(.cueEvent(own))
        let merged = try await RecordMerger.restore(archive, into: partial)
        #expect(merged.scriptsAdded == 1)
        #expect(merged.sessionsAdded == 1)
        #expect(merged.versionsAdded + merged.recordsAdded == 5)
        #expect(merged.alreadyPresent == 6)
        #expect(await partial.factCount == 10)
        #expect(await partial.records(sessionID: seeded.sessions[0].id).contains { $0.id == own.id })
    }

    /// Respaldo de formato 1 tal como lo escribe la app 0.1.0. Congelado: nunca se edita. Si el formato cambia,
    /// este archivo se tiene que seguir abriendo. Le faltan los campos opcionales y trae uno que esta versión no conoce.
    static let formatV1 = """
    {
      "formatVersion": 1,
      "schemaVersion": 1,
      "createdAt": 786000000.5,
      "exportedBy": "Labkia 0.1.0",
      "scripts": [
        {"id": "0192f3a0-0000-7000-8000-000000000001", "title": "Pitch", "createdAt": 785990000,
         "currentVersionID": "0192f3a0-0000-7000-8000-000000000002", "schemaVersion": 1}
      ],
      "sessions": [
        {"id": "0192f3a0-0000-7000-8000-000000000003", "scriptID": "0192f3a0-0000-7000-8000-000000000001",
         "scriptVersionID": "0192f3a0-0000-7000-8000-000000000002", "mode": "ensayo", "startedAt": 785995000,
         "timeZoneID": "America/Mexico_City", "status": "interrumpida", "fillerCount": 0, "schemaVersion": 1}
      ],
      "records": [
        {"scriptVersion": {"_0": {"id": "0192f3a0-0000-7000-8000-000000000002",
          "scriptID": "0192f3a0-0000-7000-8000-000000000001", "text": "Hola.", "createdAt": 785990000,
          "segments": [{"index": 0, "stableID": "hola-0", "text": "Hola.", "words": ["hola"], "pausePoints": [],
                        "isSectionStart": true}], "schemaVersion": 1}}},
        {"cueEvent": {"_0": {"id": "0192f3a0-0000-7000-8000-000000000004",
          "sessionID": "0192f3a0-0000-7000-8000-000000000003", "t": 4.5, "segmentStableID": "hola-0",
          "segmentIndex": 0, "wordIndex": 0, "trigger": "silencio", "silenceBefore": 1.3, "maxLevel": "corta",
          "anticipated": false, "resumed": false, "schemaVersion": 1}}},
        {"cueLabel": {"_0": {"id": "0192f3a0-0000-7000-8000-000000000005",
          "cueEventID": "0192f3a0-0000-7000-8000-000000000004", "sessionID": "0192f3a0-0000-7000-8000-000000000003",
          "source": "implicita", "label": "sinRespuesta", "createdAt": 785995100, "schemaVersion": 1}}}
      ]
    }
    """

    @Test func abre_respaldos_de_versiones_anteriores() async throws {
        let archive = try BackupArchive.decode(Data(Self.formatV1.utf8))
        #expect(archive.formatVersion == 1)
        #expect(archive.scripts.map(\.title) == ["Pitch"])
        #expect(archive.scripts.first?.presentationDate == nil)
        #expect(archive.sessions.first?.status == .interrumpida)
        #expect(archive.sessions.first?.endedAt == nil)
        #expect(archive.records.count == 3)

        let store = InMemoryEventStore()
        let summary = try await RecordMerger.restore(archive, into: store)
        #expect(summary == RestoreSummary(scriptsAdded: 1, versionsAdded: 1, sessionsAdded: 1, recordsAdded: 2))
        #expect(await store.versions(scriptID: archive.scripts[0].id).map(\.text) == ["Hola."])

        // Un respaldo de una app más nueva no se abre a medias: se dice qué pasa.
        let newer = Self.formatV1.replacingOccurrences(of: "\"formatVersion\": 1", with: "\"formatVersion\": 99")
        #expect(throws: BackupError.newerFormat(found: 99, supported: BackupArchive.currentFormatVersion)) {
            try BackupArchive.decode(Data(newer.utf8))
        }
        #expect(throws: BackupError.notABackup) { try BackupArchive.decode(Data("{\"hola\": 1}".utf8)) }
    }
}
