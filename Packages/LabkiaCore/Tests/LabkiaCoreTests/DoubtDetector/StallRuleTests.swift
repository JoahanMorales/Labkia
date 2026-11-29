import Foundation
import Testing
@testable import LabkiaCore

@Suite struct StallRuleTests {
    static func talking() -> PauseState {
        var state = PauseState()
        state.isCalibrated = true
        state.isSilent = false
        return state
    }

    static func stuck(_ seconds: Double, fillers: Int, context: PauseContext = .midSentence) -> AlignmentState {
        AlignmentState(segmentIndex: 4, wordIndex: 3, confidence: 1, secondsWithoutAdvance: seconds,
                       fillersSinceAdvance: fillers, pauseContext: context)
    }

    let detector = DoubtDetector(rules: [SilenceRule(), StallRule()])

    @Test func da_pista_si_se_atora_con_muletillas_sin_avanzar() {
        #expect(!detector.decide(silence: Self.talking(), alignment: Self.stuck(2.9, fillers: 3), now: 40).shouldCue)
        let cue = detector.decide(silence: Self.talking(), alignment: Self.stuck(3.0, fillers: 3), now: 40)
        #expect(cue.shouldCue)
        #expect(cue.trigger == .atasco)
        #expect(cue.level == .corta)
        #expect(cue.threshold == 3.0)
        #expect(cue.reason == "3.0 s atorado entre muletillas sin avanzar")
        // Con el prior de la capa 2 el atasco también llega antes (tope 40 %: 1.8 s).
        let prior = PositionPrior(thresholdFactor: 0.5, startLevel: .media)
        let early = detector.decide(silence: Self.talking(), alignment: Self.stuck(1.8, fillers: 2), prior: prior, now: 40)
        #expect(early.shouldCue && early.anticipated && early.level == .media)
    }

    @Test func no_da_pista_si_improvisa_con_palabras_nuevas() {
        // Palabras propias sin muletillas: el puntero no avanza, pero no es una traba.
        #expect(!detector.decide(silence: Self.talking(), alignment: Self.stuck(6, fillers: 0), now: 40).shouldCue)
        // Una sola muletilla suelta tampoco basta.
        #expect(!detector.decide(silence: Self.talking(), alignment: Self.stuck(6, fillers: 1), now: 40).shouldCue)
    }

    @Test func sin_reconocimiento_no_dispara_atasco() {
        let decision = detector.decide(silence: Self.talking(), alignment: Self.stuck(8, fillers: 5), now: 40,
                                       recognitionAvailable: false)
        #expect(!decision.shouldCue)
        // Y si está callado, la que decide es la regla de silencio, no el atasco.
        var silent = Self.talking()
        silent.isSilent = true
        silent.silenceDuration = 1.0
        silent.medianPause = 0.4
        let bySilence = detector.decide(silence: silent, alignment: Self.stuck(4, fillers: 3), now: 41)
        #expect(bySilence.shouldCue && bySilence.trigger == .silencio)
    }
}
