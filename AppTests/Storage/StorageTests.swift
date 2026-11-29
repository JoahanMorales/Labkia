import Foundation
import LabkiaCore
import SwiftData
import Testing
@testable import Labkia

@Suite(.serialized) struct StorageTests {
    static func store(inMemory: Bool = true, at url: URL? = nil) throws -> SwiftDataEventStore {
        SwiftDataEventStore(modelContainer: try LabkiaStorage.container(at: url, inMemory: inMemory))
    }

    static func id(_ ms: UInt64) -> UUID {
        var generator = SystemRandomNumberGenerator()
        return RecordID.make(at: Date(timeIntervalSince1970: Double(ms) / 1000), using: &generator)
    }

    @Test func guarda_y_lee_cada_tipo_de_registro() async throws {
        let store = try Self.store()
        let scriptID = UUID()
        let session = Session(id: Self.id(1_798_000_000_000), scriptID: scriptID, scriptVersionID: UUID(),
                              startedAt: Date(timeIntervalSince1970: 1_798_000_000), timeZoneID: "America/Mexico_City")
        let version = ScriptVersion(id: Self.id(1_798_000_000_001), scriptID: scriptID, text: "Hola.",
                                    segments: ScriptSegmenter.segment("Hola."), createdAt: Date())
        let cue = CueEvent(id: Self.id(1_798_000_000_010), sessionID: session.id, t: 5, segmentStableID: "s", segmentIndex: 0,
                           wordIndex: 1, trigger: .silencio, silenceBefore: 1.1, maxLevel: .media, resumed: true, secondsToResume: 0.8)
        let facts: [Record] = [
            .sessionContext(SessionContext(id: Self.id(1_798_000_000_002), sessionID: session.id, appVersion: "0.1.0",
                                           engineVersion: LabkiaCore.engineVersion, detectorConfig: .v0, deviceModel: "iPhone",
                                           osVersion: "27.2", audioRoute: "bluetooth", recognizer: nil)),
            .streamChunk(StreamChunk(id: Self.id(1_798_000_000_003), sessionID: session.id, sequence: 0,
                                     frames: [AudioFrame(t: 0, rms: 0.01)],
                                     words: [RecognizedWord(text: "hola", isFinal: false, spokenAt: 0.1, receivedAt: 0.5)])),
            .cueEvent(cue),
            .cueLabel(CueLabelEvent(id: Self.id(1_798_000_000_020), cueEventID: cue.id, sessionID: session.id,
                                    source: .usuario, label: .necesaria, createdAt: Date())),
            .candidate(CandidateDecision(id: Self.id(1_798_000_000_030), sessionID: session.id, segmentIndex: 0, wordIndex: 1,
                                         decision: DoubtDecision(t: 4, shouldCue: false, reason: "r", measuredSilence: 0.7, threshold: 1))),
        ]
        try await store.upsert(Script(id: scriptID, title: "Pitch", createdAt: Date(), currentVersionID: version.id))
        try await store.upsert(session)
        try await store.append(.scriptVersion(version))
        for fact in facts.reversed() { try await store.append(fact) }       // desordenados a propósito
        try await store.append(facts[2])                                     // agregar dos veces no duplica

        #expect(try await store.records(sessionID: session.id) == facts)   // en el orden en que ocurrieron
        #expect(try await store.versions(scriptID: scriptID) == [version])
        #expect(try await store.sessions(scriptID: scriptID) == [session])
        #expect(try await store.scripts().map(\.title) == ["Pitch"])
        var closed = session
        closed.status = .completa
        try await store.upsert(closed)
        #expect(try await store.sessions(scriptID: nil) == [closed])
        try await store.saveCache(UserBaseline(medianPause: 0.4), key: "baseline", at: Date())
        #expect(try await store.cache(UserBaseline.self, key: "baseline")?.medianPause == 0.4)
        try await store.deleteAll()
        #expect(try await store.records(sessionID: session.id).isEmpty)
        #expect(try await store.scripts().isEmpty)
    }

    @Test func el_esquema_cumple_las_reglas_de_cloudkit() {
        let schema = Schema(versionedSchema: LabkiaSchemaV1.self)
        #expect(schema.entities.count == 4)
        for entity in schema.entities {
            #expect(entity.relationships.isEmpty, "\(entity.name) no debe tener relaciones")
            for attribute in entity.attributes {
                #expect(!attribute.options.contains(.unique), "\(entity.name).\(attribute.name) no puede ser único")
                #expect(attribute.isOptional || attribute.defaultValue != nil,
                        "\(entity.name).\(attribute.name) debe ser opcional o tener valor por defecto")
            }
        }
    }

    @Test func una_sesion_cortada_a_la_mitad_se_recupera_al_abrir() async throws {
        let url = URL.temporaryDirectory.appending(path: "labkia-\(UUID().uuidString)/Labkia.store")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let clock = ManualClock()
        let session = Session(id: Self.id(1_798_000_000_000), scriptID: UUID(), scriptVersionID: UUID(),
                              startedAt: clock.now, timeZoneID: "America/Mexico_City")
        do {
            let journal = SessionJournal(store: try Self.store(inMemory: false, at: url), clock: clock)
            try await journal.begin(session: session, context: SessionContext(
                id: UUID(), sessionID: session.id, appVersion: "0.1.0", engineVersion: LabkiaCore.engineVersion,
                detectorConfig: .v0, deviceModel: "iPhone", osVersion: "27.2", audioRoute: "integrado", recognizer: nil))
            for k in 0..<150 { try await journal.record(AudioFrame(t: Double(k) * 0.02, rms: 0.05)) }   // 3 s
        }   // la app se cierra aquí, sin terminar la sesión
        let reopened = try Self.store(inMemory: false, at: url)
        let recovered = try await SessionJournal.recoverInterrupted(store: reopened, clock: clock)

        #expect(recovered.map(\.id) == [session.id])
        #expect(try await reopened.sessions(scriptID: nil).first?.status == .interrumpida)
        let chunks = try await reopened.records(sessionID: session.id).filter { if case .streamChunk = $0 { true } else { false } }
        #expect(!chunks.isEmpty)
    }

    @Test func el_store_vive_en_application_support_y_los_audios_en_caches() {
        #expect(LabkiaStorage.defaultStoreURL.path(percentEncoded: false).contains("Library/Application Support/Labkia/Labkia.store"))
        #expect(LabkiaStorage.cueAudioDirectory.path(percentEncoded: false).contains("Library/Caches/Labkia/cues"))
    }
}
