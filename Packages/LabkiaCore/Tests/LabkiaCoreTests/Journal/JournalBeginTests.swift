import Foundation
import Testing
@testable import LabkiaCore

/// Seguimiento de la revisión de LBK-037: empezar otra sesión no debe perder lo pendiente de la anterior.
@Suite struct JournalBeginTests {
    @Test func empezar_otra_sesion_guarda_lo_pendiente_de_la_anterior() async throws {
        let clock = FakeClock()
        let store = InMemoryEventStore()
        let journal = SessionJournal(store: store, clock: clock)
        let first = SessionBuilder.session(startedAt: clock.now, status: .enCurso)
        let second = SessionBuilder.session(startedAt: clock.now.addingTimeInterval(60), status: .enCurso)
        let context = { (id: UUID) in
            SessionContext(id: UUID(), sessionID: id, appVersion: "0.1.0", engineVersion: LabkiaCore.engineVersion,
                           detectorConfig: .v0, deviceModel: "iPhone", osVersion: "27.2", audioRoute: "integrado",
                           recognizer: nil)
        }
        try await journal.begin(session: first, context: context(first.id))
        for k in 0..<50 { try await journal.record(AudioFrame(t: Double(k) * 0.02, rms: 0.05)) }   // 1 s sin escribir
        try await journal.begin(session: second, context: context(second.id))
        try await journal.record(AudioFrame(t: 0, rms: 0.05))
        try await journal.flush()

        let firstChunks = (await store.records(sessionID: first.id)).compactMap { if case .streamChunk(let c) = $0 { c } else { nil } }
        let secondChunks = (await store.records(sessionID: second.id)).compactMap { if case .streamChunk(let c) = $0 { c } else { nil } }
        #expect(firstChunks.reduce(0) { $0 + $1.frames.count } == 50)
        #expect(secondChunks.reduce(0) { $0 + $1.frames.count } == 1)
        #expect(secondChunks.first?.sequence == 0)
    }
}
