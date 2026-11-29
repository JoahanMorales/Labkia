import Foundation
import Testing
@testable import LabkiaCore

@Suite struct SessionTests {
    static let segment = Segment(index: 6, stableID: "sopla-0", text: "Cuando te quedas callado…",
                                 words: ["cuando", "te", "quedas", "callado"])

    static func make() -> (SessionRecorder, InMemoryEventStore, FakeClock, Session) {
        let clock = FakeClock()
        let store = InMemoryEventStore()
        let session = SessionBuilder.session(startedAt: clock.now, status: .enCurso)
        return (SessionRecorder(store: store, clock: clock, session: session), store, clock, session)
    }

    static func cues(_ records: [Record]) -> [CueEvent] {
        records.compactMap { if case .cueEvent(let e) = $0 { e } else { nil } }
    }

    static func labels(_ records: [Record]) -> [CueLabelEvent] {
        records.compactMap { if case .cueLabel(let l) = $0 { l } else { nil } }
    }

    @Test func registra_evento_con_palabra_y_silencio_previo() async throws {
        let (recorder, store, _, session) = Self.make()
        try await recorder.start()
        try await recorder.cueStarted(t: 55.4, segment: Self.segment, wordIndex: 10, trigger: .silencio,
                                  silenceBefore: 1.0, level: .corta, anticipated: false)
        try await recorder.pointerAdvanced(spokenAt: 55.9)

        let cue = try #require(Self.cues(await store.records(sessionID: session.id)).first)
        #expect(cue.segmentStableID == "sopla-0")
        #expect(cue.segmentIndex == 6)
        #expect(cue.wordIndex == 10)
        #expect(cue.trigger == .silencio)
        #expect(cue.silenceBefore == 1.0)
        #expect(cue.maxLevel == .corta)
        #expect(cue.t == 55.4)
        #expect(cue.id.uuidString.dropFirst(14).first == "7")    // id UUIDv7
        #expect(await store.sessions(scriptID: nil).first?.status == .enCurso)
    }

    @Test func marca_que_retomo_cuando_el_puntero_avanza() async throws {
        let (recorder, store, _, session) = Self.make()
        try await recorder.start()
        try await recorder.cueStarted(t: 20, segment: Self.segment, wordIndex: 2, trigger: .atasco, silenceBefore: 0,
                                  level: .corta, anticipated: true)
        await recorder.cueEscalated(to: .media)
        await recorder.cueEscalated(to: .larga)
        try await recorder.pointerAdvanced(spokenAt: 23.2)
        // Una pista sin avance antes de cerrar queda como "no retomó".
        try await recorder.cueStarted(t: 40, segment: Self.segment, wordIndex: 3, trigger: .silencio, silenceBefore: 2.1,
                                  level: .corta, anticipated: false)
        try await recorder.finish(at: 45, wordsSpoken: 90, fillers: 4, completion: 0.8)

        let cues = Self.cues(await store.records(sessionID: session.id))
        try #require(cues.count == 2)
        #expect(cues[0].maxLevel == .larga)
        #expect(cues[0].resumed)
        #expect(abs((cues[0].secondsToResume ?? 0) - 3.2) < 1e-9)
        #expect(cues[0].anticipated)
        #expect(!cues[1].resumed)
        #expect(cues[1].secondsToResume == nil)
        // Avanzar sin pista pendiente no inventa eventos.
        try await recorder.pointerAdvanced(spokenAt: 50)
        #expect(Self.cues(await store.records(sessionID: session.id)).count == 2)
    }

    @Test func etiqueta_sobraba_si_retoma_antes_de_0_3_segundos() async throws {
        let (recorder, store, _, session) = Self.make()
        try await recorder.start()
        try await recorder.cueStarted(t: 10, segment: Self.segment, wordIndex: 1, trigger: .silencio, silenceBefore: 1.0,
                                  level: .corta, anticipated: false)
        try await recorder.pointerAdvanced(spokenAt: 10.2)       // retomó solo: la pista sobraba
        try await recorder.cueStarted(t: 30, segment: Self.segment, wordIndex: 2, trigger: .silencio, silenceBefore: 1.1,
                                  level: .corta, anticipated: false)
        try await recorder.pointerAdvanced(spokenAt: 31)         // retomó con la pista: ayudó

        let records = await store.records(sessionID: session.id)
        let cues = Self.cues(records)
        try #require(cues.count == 2)
        #expect(SessionRecorder.effectiveLabel(for: cues[0].id, in: records) == .sobraba)
        #expect(SessionRecorder.effectiveLabel(for: cues[1].id, in: records) == .necesaria)
        #expect(Self.labels(records).allSatisfy { $0.source == .implicita })
    }

    @Test func las_etiquetas_se_agregan_sin_borrar_las_anteriores() async throws {
        let (recorder, store, clock, session) = Self.make()
        try await recorder.start()
        try await recorder.cueStarted(t: 10, segment: Self.segment, wordIndex: 1, trigger: .silencio, silenceBefore: 1.0,
                                  level: .corta, anticipated: false)
        try await recorder.pointerAdvanced(spokenAt: 10.1)       // implícita: sobraba
        let id = try #require(Self.cues(await store.records(sessionID: session.id)).first?.id)
        clock.advance(by: 60)
        try await recorder.label(event: id, as: .necesaria)       // el usuario dice que sí la necesitaba
        clock.advance(by: 60)
        try await recorder.label(event: id, as: .sobraba)         // y luego cambia de opinión

        let records = await store.records(sessionID: session.id)
        #expect(Self.labels(records).count == 3)
        #expect(Self.labels(records).filter { $0.source == .usuario }.map(\.label) == [.necesaria, .sobraba])
        #expect(SessionRecorder.effectiveLabel(for: id, in: records) == .sobraba)
    }

    @Test func registra_decisiones_de_no_dar_pista_en_silencios_candidatos() async throws {
        let (recorder, store, clock, session) = Self.make()
        try await recorder.start()
        let alignment = AlignmentState(segmentIndex: 2, wordIndex: 18, confidence: 1, pauseContext: .sentenceEnd)
        let natural = DoubtDecision(t: 30, shouldCue: false, reason: "1.2 s de pausa al final de una oración: aún no",
                                    measuredSilence: 1.2, threshold: 2.0)
        let tiny = DoubtDecision(t: 31, shouldCue: false, reason: "0.3 s", measuredSilence: 0.3, threshold: 1.0)
        try await recorder.candidate(natural, alignment: alignment, signals: ["silencio_relativo": 3.0])
        try await recorder.candidate(tiny, alignment: alignment)
        clock.advance(by: 180)
        let closed = try await recorder.finish(at: 180, wordsSpoken: 390, fillers: 5, completion: 1)

        let candidates = (await store.records(sessionID: session.id))
            .compactMap { if case .candidate(let c) = $0 { c } else { nil } }
        try #require(candidates.count == 1)
        #expect(candidates[0].decision == natural)
        #expect(candidates[0].segmentIndex == 2 && candidates[0].wordIndex == 18)
        #expect(candidates[0].signals["silencio_relativo"] == 3.0)
        // La sesión cierra con estado, fin y estadísticas; ningún registro guarda audio.
        #expect(closed.status == .completa)
        #expect(closed.endedAt == clock.now)
        #expect(abs((closed.wordsPerMinute ?? 0) - 130) < 1e-9)    // 390 palabras en 3 min
        #expect(closed.fillerCount == 5)
        #expect(await store.sessions(scriptID: nil).first == closed)
    }

    @Test func una_pista_nueva_con_otra_pendiente_guarda_la_anterior() async throws {
        let (recorder, store, _, session) = Self.make()
        try await recorder.start()
        try await recorder.cueStarted(t: 10, segment: Self.segment, wordIndex: 1, trigger: .silencio, silenceBefore: 1.0,
                                      level: .corta, anticipated: false)
        try await recorder.cueStarted(t: 14, segment: Self.segment, wordIndex: 1, trigger: .atasco, silenceBefore: 0,
                                      level: .corta, anticipated: false)
        try await recorder.pointerAdvanced(spokenAt: 15)
        let first = try await recorder.finish(at: 20, wordsSpoken: 10, fillers: 0, completion: 0.1)
        let second = try await recorder.finish(at: 99, wordsSpoken: 999, fillers: 9, completion: 1)

        let cues = Self.cues(await store.records(sessionID: session.id))
        try #require(cues.count == 2)
        #expect(!cues[0].resumed && cues[0].t == 10)
        #expect(cues[1].resumed && cues[1].t == 14)
        #expect(second == first)                                  // cerrar dos veces no reescribe
    }
}
