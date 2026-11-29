import Foundation
import Testing
@testable import LabkiaCore

/// Seguimiento de la revisión de LBK-012: un día solo es "limpio" para una oración si la sesión la alcanzó.
@Suite struct SessionSummaryCoverageTests {
    static let segments = ScriptSegmenter.segment("Uno dos tres. Cuatro cinco seis. Siete ocho nueve. Diez once doce.")
    static let start = Date(timeIntervalSince1970: 1_798_000_000)

    static func run(daysAgo: Double, status: SessionStatus = .completa, completion: Double? = 1, version: UUID = UUID()) -> SessionCues {
        var s = SessionBuilder.session(startedAt: start.addingTimeInterval(-daysAgo * 86_400), status: status)
        s.completion = completion
        s.scriptVersionID = version
        return SessionCues(session: s, cues: [])
    }

    @Test func una_sesion_interrumpida_solo_cuenta_lo_que_alcanzo() {
        // Ayer se interrumpió a la mitad: las oraciones 3 y 4 no se ensayaron, no pueden estar dominadas.
        let summary = SessionSummary.build(session: Self.run(daysAgo: 0),
                                           history: [Self.run(daysAgo: 1, status: .interrumpida, completion: 0.5)],
                                           segments: Self.segments)
        #expect(summary.segments.map(\.mastery) == [.dominada, .dominada, .casi, .casi])
        // Sin dato de avance, una interrumpida no cuenta para ninguna.
        let unknown = SessionSummary.build(session: Self.run(daysAgo: 0),
                                           history: [Self.run(daysAgo: 1, status: .interrumpida, completion: nil)],
                                           segments: Self.segments)
        #expect(unknown.segments.map(\.mastery) == [.casi, .casi, .casi, .casi])
    }

    @Test func una_oracion_nueva_no_cuenta_dias_anteriores_a_que_existiera() {
        let oldVersion = UUID()
        let old = ScriptSegmenter.segment("Uno dos tres. Cuatro cinco seis. Siete ocho nueve.")
        let summary = SessionSummary.build(session: Self.run(daysAgo: 0),
                                           history: [Self.run(daysAgo: 1, version: oldVersion)],
                                           segments: Self.segments, segmentsByVersion: [oldVersion: old])
        #expect(summary.segments.map(\.mastery) == [.dominada, .dominada, .dominada, .casi])
    }
}
