import Foundation
import Testing
@testable import LabkiaCore

/// Riesgo continuo (LBK-065): el umbral de silencio a media oración baja donde es probable la traba.
@Suite struct RiskScoreTests {
    /// v2 con el riesgo encendido hasta 0.5 s.
    private static var config: DetectorConfig {
        var config = DetectorConfig.v2
        config.riskFloorSeconds = 0.5
        return config
    }

    private static func silence(_ seconds: Double) -> PauseState {
        var state = PauseState()
        state.isCalibrated = true
        state.isSilent = true
        state.silenceStart = 10
        state.silenceDuration = seconds
        return state
    }

    private static func input(silence seconds: Double, risk: RiskScore?, context: PauseContext = .midSentence) -> DoubtInput {
        DoubtInput(now: 10 + seconds, silence: silence(seconds),
                   alignment: AlignmentState(segmentIndex: 0, wordIndex: 3, confidence: 1, pauseContext: context),
                   risk: risk)
    }

    @Test func el_riesgo_alto_baja_el_umbral_hasta_el_piso() {
        let rule = SilenceRule()
        let high = RiskScore(prior: 1, text: 1, rhythm: 1, total: 1)
        let decision = rule.evaluate(Self.input(silence: 0.5, risk: high), config: Self.config)
        #expect(abs(decision.threshold - 0.5) < 1e-9)
        #expect(decision.shouldCue)
        // A la mitad del riesgo, a la mitad del camino entre el umbral base (0.8 s) y el piso.
        let half = rule.evaluate(Self.input(silence: 0.5, risk: RiskScore(total: 0.5)), config: Self.config)
        #expect(abs(half.threshold - 0.65) < 1e-9)
        #expect(!half.shouldCue)
        // El puntaje y sus tres partes quedan en la razón, para entrenar después con esos datos.
        #expect(decision.reason.contains("riesgo 1.00"))
        #expect(decision.reason.contains("prior 1.00") && decision.reason.contains("texto 1.00") && decision.reason.contains("ritmo 1.00"))
    }

    @Test func el_riesgo_bajo_deja_el_umbral_igual() {
        let rule = SilenceRule()
        let base = rule.evaluate(Self.input(silence: 0.6, risk: nil), config: Self.config)
        let low = rule.evaluate(Self.input(silence: 0.6, risk: RiskScore.none), config: Self.config)
        #expect(abs(base.threshold - 0.8) < 1e-9)
        #expect(low.threshold == base.threshold)
        #expect(!low.shouldCue)

        // Apagado (v0, v1 y v2 de fábrica… el campo en 0): ni el riesgo más alto cambia nada.
        var off = Self.config
        off.riskFloorSeconds = 0
        let ignored = rule.evaluate(Self.input(silence: 0.6, risk: RiskScore(total: 1)), config: off)
        #expect(ignored.threshold == base.threshold)
        #expect(DetectorConfig.v0.riskFloorSeconds == 0 && DetectorConfig.v1.riskFloorSeconds == 0)

        // Solo a media oración: una coma o un fin de oración conservan su umbral.
        let comma = rule.evaluate(Self.input(silence: 0.6, risk: RiskScore(total: 1), context: .naturalPause), config: Self.config)
        #expect(comma.threshold == Self.config.naturalPauseThresholdSeconds)
        let end = rule.evaluate(Self.input(silence: 0.6, risk: RiskScore(total: 1), context: .sentenceEnd), config: Self.config)
        #expect(end.threshold == Self.config.sentenceEndThresholdSeconds)
    }

    @Test func una_palabra_larga_o_un_numero_suben_el_riesgo() {
        let plain = RiskScore.text(of: "casa", isSentenceStart: false)
        #expect(plain == 0)
        #expect(RiskScore.text(of: "internacionalización", isSentenceStart: false) > plain)
        #expect(RiskScore.text(of: "2026,", isSentenceStart: false) > plain)
        #expect(RiskScore.text(of: "UPIIXIA", isSentenceStart: false) > plain)
        #expect(RiskScore.text(of: "Cristopher", isSentenceStart: false) > plain)
        #expect(RiskScore.text(of: "casa", isSentenceStart: true) > plain)
        // La mayúscula del inicio de oración no cuenta como nombre propio.
        #expect(RiskScore.text(of: "Casa", isSentenceStart: true) == RiskScore.text(of: "casa", isSentenceStart: true))
        #expect(RiskScore.text(of: "internacionalización", isSentenceStart: true) <= 1)
    }

    @Test func el_ritmo_que_se_frena_sube_el_riesgo() {
        #expect(RiskScore.rhythm(lastGap: 0.3, medianGap: 0.3) == 0)
        #expect(RiskScore.rhythm(lastGap: nil, medianGap: 0.3) == 0)
        #expect(RiskScore.rhythm(lastGap: 0.45, medianGap: 0.3) > 0)
        #expect(RiskScore.rhythm(lastGap: 0.6, medianGap: 0.3) == 1)
        #expect(RiskScore.rhythm(lastGap: 2.0, medianGap: 0.3) == 1)
    }

    @Test func el_puntaje_junta_las_tres_senales_con_sus_pesos() {
        let config = Self.config
        #expect(RiskScore.combine(prior: .neutral, text: 0, rhythm: 0, config: config).total == 0)
        let text = RiskScore.combine(prior: .neutral, text: 1, rhythm: 0, config: config)
        #expect(abs(text.total - config.riskTextWeight) < 1e-9)
        let all = RiskScore.combine(prior: PositionPrior(thresholdFactor: 0.5), text: 1, rhythm: 1, config: config)
        #expect(all.total == 1)         // acotado
        #expect(all.prior == 1)         // la reducción máxima del prior (0.4) ya es riesgo 1
    }

    @Test func con_riesgo_el_motor_sopla_antes_de_una_palabra_dificil() async throws {
        // Dos oraciones iguales salvo la palabra donde se calla: una corta y una larga.
        func delay(script: String) async throws -> Double {
            let segments = ScriptSegmenter.segment(script)
            let speaker = SpySpeaker()
            let engine = RehearsalEngine(segments: segments, speaker: speaker, config: Self.config)
            var t = 0.0
            func feed(_ rms: Double, until end: Double) async throws -> Double? {
                while t < end - 1e-9 {
                    let outputs = try await engine.process(AudioFrame(t: t, rms: rms))
                    t += 0.02
                    if outputs.contains(where: { if case .cue = $0 { true } else { false } }) { return t }
                }
                return nil
            }
            _ = try await feed(0.001, until: 2.0)                      // calibración en silencio
            _ = try await feed(0.2, until: 3.0)                        // habla
            for (index, word) in segments[0].words.prefix(3).enumerated() {
                _ = try await engine.process(RecognizedWord(text: word, isFinal: true, spokenAt: 2.1 + Double(index) * 0.3,
                                                            receivedAt: 2.2 + Double(index) * 0.3))
            }
            let silenceStart = t
            let cueAt = try #require(try await feed(0.001, until: 6.0))
            return cueAt - silenceStart
        }
        let easy = try await delay(script: "Hoy les quiero contar una cosa muy sencilla de entender.")
        let hard = try await delay(script: "Hoy les quiero internacionalización una cosa muy sencilla de entender.")
        #expect(hard < easy - 0.05)
    }
}

private actor SpySpeaker: CueSpeaking {
    func prepare(_ requests: [CueAudioRequest]) async throws -> [SegmentAudio] { [] }
    func play(_ cue: Cue) async {}
    func cancel() async {}
}
