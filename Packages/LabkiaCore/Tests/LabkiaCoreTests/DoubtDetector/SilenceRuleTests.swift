import Foundation
import Testing
@testable import LabkiaCore

@Suite struct SilenceRuleTests {
    static func silence(_ seconds: Double, median: Double? = 0.4) -> PauseState {
        var state = PauseState()
        state.isCalibrated = true
        state.isSilent = seconds > 0
        state.silenceStart = 50
        state.silenceDuration = seconds
        state.medianPause = median
        return state
    }

    static func at(_ context: PauseContext) -> AlignmentState {
        AlignmentState(segmentIndex: 6, wordIndex: 10, confidence: 1, pauseContext: context)
    }

    let detector = DoubtDetector()

    @Test func da_pista_tras_silencio_a_media_oracion() {
        let early = detector.decide(silence: Self.silence(0.98), alignment: Self.at(.midSentence), now: 50.98)
        #expect(!early.shouldCue)
        #expect(early.threshold == 1.0)                      // max(0.9, 2.5 × 0.4)
        let cue = detector.decide(silence: Self.silence(1.0), alignment: Self.at(.midSentence), now: 51.0)
        #expect(cue.shouldCue)
        #expect(cue.trigger == .silencio)
        #expect(cue.level == .corta)
        #expect(cue.measuredSilence == 1.0)
        #expect(cue.reason == "1.0 s callado a media oración")
        #expect(!cue.anticipated)
        // Hablando no hay pista, por largo que haya sido el último silencio.
        #expect(!detector.decide(silence: Self.silence(0), alignment: Self.at(.midSentence), now: 52).shouldCue)
    }

    @Test func umbral_intermedio_en_comas() {
        let comma = Self.at(.naturalPause)
        #expect(!detector.decide(silence: Self.silence(1.2), alignment: comma, now: 51.2).shouldCue)
        let cue = detector.decide(silence: Self.silence(1.4), alignment: comma, now: 51.4)
        #expect(cue.shouldCue)
        #expect(cue.threshold == 1.4)
        #expect(cue.reason == "1.4 s callado en una pausa natural")
    }

    @Test func no_da_pista_en_pausa_de_fin_de_oracion() {
        let end = Self.at(.sentenceEnd)
        let natural = detector.decide(silence: Self.silence(1.2), alignment: end, now: 51.2)
        #expect(!natural.shouldCue)
        #expect(natural.threshold == 2.0)
        #expect(natural.reason == "1.2 s de pausa al final de una oración: aún no")
        #expect(detector.decide(silence: Self.silence(2.0), alignment: end, now: 52).shouldCue)
    }

    @Test func usa_la_pausa_mediana_del_usuario() {
        // Quien hace pausas largas (mediana 0.6) necesita más silencio para que se le sople: 2.5 × 0.6 = 1.5.
        let slow = detector.decide(silence: Self.silence(1.4, median: 0.6), alignment: Self.at(.midSentence), now: 51.4)
        #expect(!slow.shouldCue)
        #expect(abs(slow.threshold - 1.5) < 1e-9)
        // Sin pausas en esta sesión, usa la de sesiones anteriores; sin ninguna, el mínimo de 0.9 s.
        let fromBaseline = detector.decide(silence: Self.silence(1.0, median: nil), alignment: Self.at(.midSentence),
                                           baseline: UserBaseline(medianPause: 0.5), now: 51)
        #expect(abs(fromBaseline.threshold - 1.25) < 1e-9)
        let none = detector.decide(silence: Self.silence(0.9, median: nil), alignment: Self.at(.midSentence), now: 51)
        #expect(none.threshold == 0.9)
        #expect(none.shouldCue)
    }

    @Test func aplica_el_prior_sin_bajar_de_0_6_segundos() {
        let prior = PositionPrior(thresholdFactor: 0.5, startLevel: .media)
        let cue = detector.decide(silence: Self.silence(0.6), alignment: Self.at(.midSentence), prior: prior, now: 50.6)
        #expect(cue.shouldCue)
        #expect(cue.threshold == 0.6)                        // 1.0 × 0.6 (tope 40 %), piso 0.6
        #expect(cue.anticipated)
        #expect(cue.level == .media)
        #expect(cue.reason == "0.6 s callado a media oración (pista anticipada: aquí ya te trabaste)")
        let end = detector.decide(silence: Self.silence(1.2), alignment: Self.at(.sentenceEnd), prior: prior, now: 51.2)
        #expect(end.shouldCue)                               // 2.0 × 0.6 = 1.2
        #expect(abs(end.threshold - 1.2) < 1e-9)
    }
}
