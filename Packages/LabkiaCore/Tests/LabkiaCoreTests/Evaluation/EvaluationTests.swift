import Foundation
import Testing
@testable import LabkiaCore

@Suite struct EvaluationTests {
    @Test func evalua_toda_la_suite_y_falla_si_falta_una_pista_esperada() async throws {
        let report = try await SuiteRunner.run(fixtures: FixtureLoader.fixturesDirectory)
        #expect(report.entries.count >= 8)                       // el pitch y los 7 casos de eval/
        #expect(report.passed, "falló: \(report.entries.filter { !$0.passed }.map(\.name))")

        // Si la línea esperara una pista que el motor no da, la suite falla.
        var timeline = try FixtureLoader.pitchTimeline()
        timeline.expected.append(ExpectedCue(segment: 2, word: 0, level: .corta, trigger: .silencio, afterSilence: 1.2))
        let segments = ScriptSegmenter.segment(try FixtureLoader.text("scripts/pitch-labkia.txt"))
        let broken = try await SuiteRunner.run([("pitch-con-una-de-mas", timeline, segments)])
        #expect(!broken.passed)
        #expect(broken.entries.first?.metrics.missedCues == 1)
    }

    @Test func el_reporte_trae_sobra_faltan_y_retraso() async throws {
        var timeline = try FixtureLoader.pitchTimeline()
        timeline.expected.removeLast()                           // ahora el motor da una pista "de sobra"
        let segments = ScriptSegmenter.segment(try FixtureLoader.text("scripts/pitch-labkia.txt"))
        let report = try await SuiteRunner.run([("pitch-una-de-sobra", timeline, segments)])
        let entry = try #require(report.entries.first)
        #expect(entry.metrics.extraCues == 1)
        #expect(entry.metrics.missedCues == 0)

        let table = SuiteRunner.table(report)
        #expect(table.contains("pitch-una-de-sobra"))
        #expect(table.contains("de sobra") && table.contains("sin pista") && table.contains("retraso"))
        #expect(table.contains("FALLA"))
        let json = try SuiteRunner.json(report)
        let decoded = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any]
        #expect(decoded?["passed"] as? Bool == false)
        #expect((decoded?["entries"] as? [[String: Any]])?.first?["extraCues"] as? Int == 1)
    }
}
