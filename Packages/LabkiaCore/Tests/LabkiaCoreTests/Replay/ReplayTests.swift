import Foundation
import Testing
@testable import LabkiaCore

@Suite struct ReplayTests {
    static func pitch() throws -> (Timeline, [Segment]) {
        (try FixtureLoader.pitchTimeline(), ScriptSegmenter.segment(try FixtureLoader.text("scripts/pitch-labkia.txt")))
    }

    @Test func la_linea_de_tiempo_del_pitch_produce_dos_pistas() async throws {
        let (timeline, segments) = try Self.pitch()
        let result = try await TimelineReplayer.replay(timeline, segments: segments)

        #expect(result.cues.map { [$0.segment, $0.word] } == [[6, 10], [14, 0]])
        #expect(result.cues.allSatisfy { $0.level == .corta && $0.trigger == .silencio && !$0.anticipated })
        #expect(result.metrics == TimelineMetrics(expected: 2, extraCues: 0, missedCues: 0, meanDelay: result.metrics.meanDelay))
        #expect(abs(result.metrics.meanDelay ?? 1) < 0.021)       // a un bloque de 20 ms del umbral
        #expect(result.finalAlignment.segmentIndex == 19)
    }

    @Test func la_pausa_natural_de_la_oracion_3_no_da_pista() async throws {
        let (timeline, segments) = try Self.pitch()
        let natural = try #require(timeline.marks?.first { $0.kind == "pausa_natural_fin_de_oracion" })
        let result = try await TimelineReplayer.replay(timeline, segments: segments)
        #expect(!result.cues.contains { $0.t >= natural.start && $0.t <= natural.start + natural.duration + 0.5 })
        #expect(!result.cues.contains { $0.segment == 3 && $0.word == 0 })
    }

    @Test func la_misma_linea_de_tiempo_da_las_mismas_decisiones() async throws {
        let (timeline, segments) = try Self.pitch()
        let first = try await TimelineReplayer.replay(timeline, segments: segments)
        let second = try await TimelineReplayer.replay(timeline, segments: segments)
        #expect(first == second)
    }

    @Test func una_sesion_guardada_en_el_diario_se_reproduce_con_las_mismas_decisiones() async throws {
        let (timeline, segments) = try Self.pitch()
        // Una sesión "real": el motor corre con diario; luego se reconstruye desde lo guardado y se reproduce.
        let clock = FakeClock()
        let store = InMemoryEventStore()
        let session = SessionBuilder.session(startedAt: clock.now, status: .enCurso)
        let journal = SessionJournal(store: store, clock: clock)
        try await journal.begin(session: session, context: SessionContext(
            id: UUID(), sessionID: session.id, appVersion: "0.1.0", engineVersion: LabkiaCore.engineVersion,
            detectorConfig: .v0, deviceModel: "iPhone", osVersion: "27.2", audioRoute: "integrado", recognizer: nil))
        let engine = RehearsalEngine(segments: segments, speaker: FakeCueSpeaker(), journal: journal)
        for event in timeline.events {
            switch event {
            case .level(let frame): _ = try await engine.process(frame)
            case .word(let word): _ = try await engine.process(word)
            }
        }
        try await engine.finish(at: timeline.events.last!.t)

        var saved = try await SessionJournal.timeline(for: session.id, store: store)
        saved.expected = timeline.expected
        let fromJournal = try await TimelineReplayer.replay(saved, segments: segments)
        let original = try await TimelineReplayer.replay(timeline, segments: segments)
        #expect(fromJournal.cues == original.cues)
        #expect(fromJournal.metrics == original.metrics)
    }
}
