import Foundation
import Testing
@testable import LabkiaCore

/// LBK-062: `DetectorConfig.v1`, más paciente a media oración, sin tocar `v0`.
@Suite struct DetectorConfigV1Tests {
    static func midSentence(silence: Double, medianPause: Double?) -> DoubtInput {
        var state = PauseState()
        state.isCalibrated = true
        state.isSilent = true
        state.silenceDuration = silence
        state.medianPause = medianPause
        return DoubtInput(now: 10, silence: state,
                          alignment: AlignmentState(segmentIndex: 6, wordIndex: 10, confidence: 1, pauseContext: .midSentence))
    }

    @Test func v1_es_mas_paciente_que_v0_a_media_oracion() {
        let rule = SilenceRule()
        let v0 = DetectorConfig.v0, v1 = DetectorConfig.v1

        #expect(v1.version == "v1")
        #expect(v1.midSentenceFloorSeconds > v0.midSentenceFloorSeconds)
        #expect(v1.medianPauseFactor > v0.medianPauseFactor)
        // Respirar 1.1 s en una frase larga (pausa mediana 0.4 s): v0 ya sopla, v1 todavía no.
        let breath = Self.midSentence(silence: 1.1, medianPause: 0.4)
        #expect(rule.evaluate(breath, config: v0).shouldCue)
        #expect(!rule.evaluate(breath, config: v1).shouldCue)
        // Sin pausa mediana todavía, manda el piso: 1.0 s basta en v0, no en v1.
        let early = Self.midSentence(silence: 1.0, medianPause: nil)
        #expect(rule.evaluate(early, config: v0).shouldCue)
        #expect(!rule.evaluate(early, config: v1).shouldCue)
        // Una traba real (1.4 s, como la del pitch) sigue recibiendo pista.
        #expect(rule.evaluate(Self.midSentence(silence: 1.4, medianPause: 0.4), config: v1).shouldCue)
        // v1 enciende lo que LBK-060 dejó apagado.
        #expect(v1.cancelOnResumedVoice)
        #expect(v1.maxCuesPerEpisode == 2)
        #expect(v1.cueCooldownSeconds > 0)
        // Lo demás queda como en v0.
        #expect(v1.naturalPauseThresholdSeconds == v0.naturalPauseThresholdSeconds)
        #expect(v1.sentenceEndThresholdSeconds == v0.sentenceEndThresholdSeconds)
        #expect(v1.stallSeconds == v0.stallSeconds)
    }

    /// Reproduce `eval/sigues-hablando-tras-la-pista.json` y devuelve las pistas que sonaron (con escalones).
    static func playedCues(_ config: DetectorConfig) async throws -> (played: [Cue], cancelled: Int) {
        let timeline = try FixtureLoader.timeline("eval/sigues-hablando-tras-la-pista.json")
        let segments = ScriptSegmenter.segment(try FixtureLoader.text("scripts/pitch-labkia.txt"))
        let speaker = FakeCueSpeaker()
        let engine = RehearsalEngine(segments: segments, speaker: speaker, config: config)
        var cancelled = 0
        for event in timeline.events {
            let outputs: [EngineOutput]
            switch event {
            case .level(let frame): outputs = try await engine.process(frame)
            case .word(let word): outputs = try await engine.process(word)
            }
            cancelled += outputs.filter { if case .cancelled = $0 { true } else { false } }.count
        }
        return (await speaker.played, cancelled)
    }

    @Test func con_v1_retomar_tras_la_pista_la_cancela_sin_escalon() async throws {
        // v0: retomar la oración desde el principio no avanza el puntero, así que la pista sube de escalón encima.
        let v0 = try await Self.playedCues(.v0)
        #expect(v0.played.map(\.level).starts(with: [.corta, .media]))
        // v1: la primera palabra que no es eco de la pista la cancela; una sola pista, corta.
        let v1 = try await Self.playedCues(.v1)
        #expect(v1.played.map(\.level) == [.corta])
        #expect(v1.cancelled == 1)
    }

    @Test func una_sesion_guardada_con_v0_se_sigue_leyendo() throws {
        // `v0` no cambió: las sesiones guardadas, las pruebas y el modo demostración lo siguen usando.
        let v0 = DetectorConfig.v0
        #expect(v0.version == "v0")
        #expect(v0.midSentenceFloorSeconds == 0.9)
        #expect(v0.medianPauseFactor == 2.5)
        #expect(v0.maxCuesPerEpisode == 3)
        #expect(v0.cueCooldownSeconds == 0)
        #expect(!v0.cancelOnResumedVoice)

        // Un contexto guardado antes de LBK-060 (sin los campos nuevos) se lee como v0, no como v1.
        let clock = FakeClock()
        let saved = SessionContext(id: UUID(), sessionID: RecordID.make(clock: clock), appVersion: "0.1",
                                   engineVersion: "0.1.0", detectorConfig: v0, deviceModel: "iPhone",
                                   osVersion: "26.1", audioRoute: "bluetooth", recognizer: nil)
        var json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(saved)) as? [String: Any])
        var config = try #require(json["detectorConfig"] as? [String: Any])
        for key in ["maxCuesPerEpisode", "cueCooldownSeconds", "cancelOnResumedVoice"] { config[key] = nil }
        json["detectorConfig"] = config
        let decoded = try JSONDecoder().decode(SessionContext.self,
                                               from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded == saved)
        #expect(decoded.detectorConfig == .v0)
        #expect(decoded.detectorConfig != .v1)

        // Y v1 también va y vuelve por JSON con su propia versión.
        let v1 = try JSONDecoder().decode(DetectorConfig.self, from: JSONEncoder().encode(DetectorConfig.v1))
        #expect(v1 == .v1)
        #expect(v1.version == "v1")
    }
}
