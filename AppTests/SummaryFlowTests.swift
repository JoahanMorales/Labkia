import Foundation
import LabkiaCore
import Testing
@testable import Labkia

/// Al terminar un ensayo aparece el resumen de esa sesión con «Ensayar lo difícil» (LBK-067).
@Suite @MainActor struct SummaryFlowTests {
    /// La muestra del resumen: el pitch con dos ensayos anteriores y el de hoy, con trabas.
    private static func seeded() async throws -> (store: InMemoryEventStore, sessions: [Session]) {
        let store = InMemoryEventStore()
        try await SummarySeed.fill(store)
        let sessions = try await store.sessions(scriptID: SummarySeed.scriptID).sorted { $0.startedAt < $1.startedAt }
        return (store, sessions)
    }

    @Test func terminar_un_ensayo_muestra_el_resumen_de_esa_sesion() async throws {
        let (store, sessions) = try await Self.seeded()
        let first = try #require(sessions.first), last = try #require(sessions.last)
        #expect(first.id != last.id)

        // El resumen es el de la sesión que se acaba de terminar, no el de la última guardada.
        let model = AfterRehearsalModel(store: store, scriptID: SummarySeed.scriptID, sessionID: first.id)
        await model.load()
        #expect(model.summary.phase == .ready)
        #expect(model.summary.session?.id == first.id)
        #expect(model.summary.cues.count == 2)      // las dos pistas de ese ensayo
    }

    @Test func ensayar_lo_dificil_abre_la_practica_de_los_tramos_con_traba() async throws {
        let (store, sessions) = try await Self.seeded()
        let last = try #require(sessions.last)
        let model = AfterRehearsalModel(store: store, scriptID: SummarySeed.scriptID, sessionID: last.id)
        await model.load()

        let request = try #require(model.hardRequest)
        #expect(request.mode == .loDificil)
        #expect(request.scriptID == SummarySeed.scriptID)
        #expect(model.hardCount > 0)
        // El ensayo trae solo las oraciones con traba (y su contexto), no el guion completo.
        let full = try #require(try await store.versions(scriptID: SummarySeed.scriptID).first)
        #expect(request.version.segments.count < full.segments.count)
        let stuck = Set(model.summary.sentences.filter { $0.mastery == .seTraba }.map(\.segment.stableID))
        #expect(!stuck.isEmpty)
        #expect(stuck.isSubset(of: Set(request.version.segments.map(\.stableID))))
    }

    @Test func sin_trabas_no_hay_nada_dificil_que_ensayar() async throws {
        let store = InMemoryEventStore()
        let segments = ScriptSegmenter.segment("Buenas tardes a todos. Hoy les presento Labkia. Gracias por venir.")
        let scriptID = UUID(), versionID = UUID(), now = Date()
        try await store.append(.scriptVersion(ScriptVersion(id: versionID, scriptID: scriptID, text: "", segments: segments,
                                                            createdAt: now)))
        try await store.upsert(Script(id: scriptID, title: "Saludo", createdAt: now, presentationDate: nil,
                                      currentVersionID: versionID))
        let session = Session(id: UUID(), scriptID: scriptID, scriptVersionID: versionID, mode: .ensayo, startedAt: now,
                              timeZoneID: "America/Mexico_City", endedAt: now.addingTimeInterval(20), status: .completa,
                              completion: 1)
        try await store.upsert(session)

        let model = AfterRehearsalModel(store: store, scriptID: scriptID, sessionID: session.id)
        await model.load()
        #expect(model.summary.phase == .ready)
        #expect(model.summary.cues.isEmpty)
        #expect(model.hardRequest == nil)
    }
}
