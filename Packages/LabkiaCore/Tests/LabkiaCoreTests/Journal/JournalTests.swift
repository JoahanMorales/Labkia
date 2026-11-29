import Foundation
import Testing
@testable import LabkiaCore

@Suite struct JournalTests {
    static func setup() -> (SessionJournal, InMemoryEventStore, FakeClock, Session, SessionContext) {
        let clock = FakeClock()
        let store = InMemoryEventStore()
        let session = SessionBuilder.session(startedAt: clock.now, status: .enCurso)
        let context = SessionContext(id: UUID(), sessionID: session.id, appVersion: "0.1.0",
                                     engineVersion: LabkiaCore.engineVersion, detectorConfig: .v0,
                                     deviceModel: "iPhone18,1", osVersion: "27.2", audioRoute: "bluetooth",
                                     recognizer: RecognizerInfo(api: "SpeechTranscriber", locale: "es-MX", onDevice: true))
        return (SessionJournal(store: store, clock: clock), store, clock, session, context)
    }

    static func chunks(_ records: [Record]) -> [StreamChunk] {
        records.compactMap { if case .streamChunk(let c) = $0 { c } else { nil } }.sorted { $0.sequence < $1.sequence }
    }

    static func frames(_ seconds: Double, from start: Double = 0) -> [AudioFrame] {
        (0..<Int((seconds / 0.02).rounded())).map { AudioFrame(t: ((start + Double($0) * 0.02) * 100).rounded() / 100, rms: 0.05) }
    }

    @Test func guarda_el_flujo_en_bloques_cada_dos_segundos() async throws {
        let (journal, store, _, session, context) = Self.setup()
        try await journal.begin(session: session, context: context)
        for frame in Self.frames(5) { try await journal.record(frame) }
        try await journal.record(RecognizedWord(text: "hola", isFinal: false, spokenAt: 4.2, receivedAt: 4.7))

        let beforeFlush = Self.chunks(await store.records(sessionID: session.id))
        #expect(beforeFlush.count == 2)                                   // 0–2 s y 2–4 s, sin esperar al final
        #expect(beforeFlush.allSatisfy { ($0.frames.last!.t - $0.frames.first!.t) < 2.0 })
        try await journal.flush()                                          // p. ej. al pasar a segundo plano
        let all = Self.chunks(await store.records(sessionID: session.id))
        #expect(all.count == 3)
        #expect(all.map(\.sequence) == [0, 1, 2])
        #expect(all.reduce(0) { $0 + $1.frames.count } == 250)
        #expect(all[2].words.map(\.text) == ["hola"])
    }

    @Test func nunca_reescribe_un_bloque_ya_guardado() async throws {
        let (journal, store, _, session, context) = Self.setup()
        try await journal.begin(session: session, context: context)
        for frame in Self.frames(2.5) { try await journal.record(frame) }
        let first = try #require(Self.chunks(await store.records(sessionID: session.id)).first)
        for frame in Self.frames(4, from: 2.5) { try await journal.record(frame) }
        try await journal.flush()
        try await journal.flush()                                          // dos flush seguidos no crean bloques vacíos
        let all = Self.chunks(await store.records(sessionID: session.id))
        #expect(all.first == first)
        #expect(Set(all.map(\.id)).count == all.count)
        #expect(all.allSatisfy { !$0.frames.isEmpty || !$0.words.isEmpty })
        #expect(all.reduce(0) { $0 + $1.frames.count } == 325)
    }

    @Test func recupera_una_sesion_interrumpida_al_abrir() async throws {
        let (journal, store, clock, session, context) = Self.setup()
        try await journal.begin(session: session, context: context)
        for frame in Self.frames(3) { try await journal.record(frame) }
        // La app se cierra aquí: no hay finish. Al abrir otra vez:
        clock.advance(by: 3600)
        let recovered = try await SessionJournal.recoverInterrupted(store: store, clock: clock)

        #expect(recovered.map(\.id) == [session.id])
        let saved = try #require(await store.sessions(scriptID: nil).first)
        #expect(saved.status == .interrumpida)
        #expect(saved.endedAt == session.startedAt.addingTimeInterval(2.0))   // fin del último bloque guardado
        #expect(!Self.chunks(await store.records(sessionID: session.id)).isEmpty)
        #expect(try await SessionJournal.recoverInterrupted(store: store, clock: clock).isEmpty)   // solo una vez
    }

    @Test func guarda_el_contexto_completo_de_la_sesion() async throws {
        let (journal, store, _, session, context) = Self.setup()
        try await journal.begin(session: session, context: context)

        let records = await store.records(sessionID: session.id)
        let saved = records.compactMap { if case .sessionContext(let c) = $0 { c } else { nil } }
        #expect(saved == [context])
        #expect(saved.first?.detectorConfig == .v0)
        #expect(await store.sessions(scriptID: nil).first?.status == .enCurso)
    }

    @Test func el_diario_se_convierte_en_una_timeline() async throws {
        let (journal, store, _, session, context) = Self.setup()
        let pitch = try FixtureLoader.pitchTimeline()
        try await journal.begin(session: session, context: context)
        for event in pitch.events {
            switch event {
            case .level(let frame): try await journal.record(frame)
            case .word(let word): try await journal.record(word)
            }
        }
        try await journal.flush()

        let rebuilt = try await SessionJournal.timeline(for: session.id, store: store)
        #expect(rebuilt.events == pitch.events)
        #expect(rebuilt.expected.isEmpty)
    }
}
