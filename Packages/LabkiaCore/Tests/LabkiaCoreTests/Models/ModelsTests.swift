import Foundation
import Testing
@testable import LabkiaCore

@Suite struct ModelsTests {
    @Test func la_linea_de_tiempo_del_pitch_se_decodifica() throws {
        let timeline = try FixtureLoader.pitchTimeline()

        #expect(timeline.name == "pitch-labkia-dos-trabas")
        #expect(timeline.segments == 20)
        #expect(timeline.sectionStarts == [0, 3, 9, 14, 17])
        #expect(timeline.expected == [
            ExpectedCue(segment: 6, word: 10, level: .corta, trigger: .silencio, afterSilence: 1.0),
            ExpectedCue(segment: 14, word: 0, level: .corta, trigger: .silencio, afterSilence: 2.0),
        ])
        guard case .level(let first) = try #require(timeline.events.first) else {
            Issue.record("el primer evento debe ser un nivel de audio")
            return
        }
        #expect(first.t == 0)
        let words = timeline.events.compactMap { if case .word(let w) = $0 { w } else { nil } }
        #expect(words.contains { !$0.isFinal && $0.receivedAt - $0.spokenAt >= 0.3 })
        #expect(zip(timeline.events, timeline.events.dropFirst()).allSatisfy { $0.t <= $1.t })
    }

    @Test func los_modelos_van_y_vuelven_por_json() throws {
        let clock = FakeClock()
        let sessionID = RecordID.make(clock: clock)
        let session = SessionBuilder.session(id: sessionID, startedAt: clock.now)
        let cue = SessionBuilder.cue(sessionID: sessionID, segment: 6, word: 10)
        let records: [Record] = [
            .cueEvent(cue),
            .cueLabel(CueLabelEvent(id: UUID(), cueEventID: cue.id, sessionID: sessionID, source: .usuario,
                                    label: .necesaria, createdAt: clock.now)),
            .streamChunk(StreamChunk(id: UUID(), sessionID: sessionID, sequence: 0,
                                     frames: [AudioFrame(t: 0, rms: 0.01, peak: 0.02)],
                                     words: [RecognizedWord(text: "hola", isFinal: false, spokenAt: 0.1, receivedAt: 0.5)])),
            .sessionContext(SessionContext(id: UUID(), sessionID: sessionID, appVersion: "0.1", engineVersion: "0.1.0",
                                           detectorConfig: .v0, deviceModel: "iPhone", osVersion: "27.2",
                                           audioRoute: "bluetooth",
                                           recognizer: RecognizerInfo(api: "SpeechTranscriber", locale: "es-MX", onDevice: true))),
        ]

        #expect(try roundTrip(session) == session)
        #expect(try roundTrip(records) == records)
        #expect(try roundTrip(try FixtureLoader.pitchTimeline()) == (try FixtureLoader.pitchTimeline()))
        #expect(try roundTrip(DetectorConfig.v0) == .v0)
        // Una configuración guardada antes de que existieran campos nuevos sigue leyéndose.
        let old = try JSONDecoder().decode(DetectorConfig.self, from: Data(#"{"version":"v0","stallSeconds":2.5}"#.utf8))
        #expect(old.stallSeconds == 2.5)
        #expect(old.sentenceEndThresholdSeconds == DetectorConfig.v0.sentenceEndThresholdSeconds)
    }

    @Test func el_reloj_falso_solo_avanza_cuando_se_le_pide() {
        let clock = FakeClock()
        let start = clock.now

        #expect(clock.now == start)
        clock.advance(by: 1.5)
        #expect(clock.now == start.addingTimeInterval(1.5))
        #expect(clock.now == start.addingTimeInterval(1.5))
    }

    @Test func el_prior_neutro_no_cambia_nada() {
        let config = DetectorConfig.v0
        let neutral = PositionPrior.neutral

        #expect(neutral.isNeutral)
        #expect(neutral.startLevel == .corta)
        for base in [0.5, 0.9, 1.0, 1.4, 2.0, 3.0] {
            #expect(neutral.adjustedThreshold(base, config: config) == base)
        }
        // Un prior fuerte baja como mucho 40 % y nunca de 0.6 s.
        let strong = PositionPrior(thresholdFactor: 0.1, startLevel: .media)
        #expect(!strong.isNeutral)
        #expect(strong.adjustedThreshold(2.0, config: config) == 1.2)
        #expect(strong.adjustedThreshold(0.9, config: config) == 0.6)
    }

    @Test func los_ids_se_ordenan_por_tiempo_y_no_chocan() {
        let clock = FakeClock()
        var ordered: [UUID] = []
        for _ in 0..<200 {
            ordered.append(RecordID.make(clock: clock))
            clock.advance(by: 0.001)
        }
        #expect(ordered.map(\.uuidString) == ordered.map(\.uuidString).sorted())
        #expect(ordered.allSatisfy { $0.uuidString.dropFirst(14).first == "7" })   // versión 7

        let sameInstant = (0..<5000).map { _ in RecordID.make(clock: clock) }
        #expect(Set(sameInstant).count == sameInstant.count)
    }

    private func roundTrip<T: Codable>(_ value: T) throws -> T {
        try JSONDecoder().decode(T.self, from: JSONEncoder().encode(value))
    }
}
