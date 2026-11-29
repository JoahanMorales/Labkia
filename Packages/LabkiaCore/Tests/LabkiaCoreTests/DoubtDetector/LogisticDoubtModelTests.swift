import Foundation
import Testing
@testable import LabkiaCore

@Suite struct LogisticDoubtModelTests {
    static let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("weights-ejemplo.json")

    static func input(silence: Double, context: PauseContext) -> DoubtInput {
        var state = PauseState()
        state.isCalibrated = true
        state.isSilent = silence > 0
        state.silenceDuration = silence
        state.medianPause = 0.4
        return DoubtInput(now: 10, silence: state,
                          alignment: AlignmentState(segmentIndex: 6, wordIndex: 10, confidence: 1, pauseContext: context))
    }

    @Test func lee_los_pesos_de_weights_json() throws {
        let model = try #require(LogisticDoubtModel.load(from: Self.file))
        #expect(model.weights.version == "ejemplo-0")
        let context = DoubtFeatures.Context(wordsInSegment: 22, isSectionStart: false)
        let stuck = model.probability(DoubtFeatures.compute(Self.input(silence: 1.6, context: .midSentence), context: context))
        let natural = model.probability(DoubtFeatures.compute(Self.input(silence: 1.2, context: .sentenceEnd), context: context))
        #expect(stuck > 0.5 && natural < 0.5)
        #expect(Set(DoubtFeatures.compute(Self.input(silence: 1, context: .midSentence), context: context).keys) == Set(DoubtFeatures.names))
    }

    @Test func sin_pesos_validos_usa_las_reglas() {
        #expect(LogisticDoubtModel.load(from: URL(fileURLWithPath: "/no/existe.json")) == nil)
        #expect(LogisticDoubtModel(weights: ModelWeights(version: "x", threshold: 0.5, weights: ["inventada": 1])) == nil)
        #expect(LogisticDoubtModel(weights: ModelWeights(version: "x", threshold: .nan, weights: ["sesgo": 1])) == nil)
        #expect(LogisticDoubtModel(weights: ModelWeights(version: "x", threshold: 1.5, weights: ["sesgo": 1])) == nil)
        // El detector por defecto sigue siendo la capa 1 (+ 2): silencio y atasco.
        #expect(DoubtDetector().rules.map { String(describing: type(of: $0)) } == ["SilenceRule"])
    }

    @Test func la_misma_entrada_da_la_misma_probabilidad() throws {
        let model = try #require(LogisticDoubtModel.load(from: Self.file))
        let features = DoubtFeatures.compute(Self.input(silence: 1.3, context: .naturalPause),
                                             context: DoubtFeatures.Context(wordsInSegment: 18, isSectionStart: true))
        let first = model.probability(features)
        #expect((0..<50).allSatisfy { _ in model.probability(features) == first })
        #expect(first > 0 && first < 1)
    }
}
