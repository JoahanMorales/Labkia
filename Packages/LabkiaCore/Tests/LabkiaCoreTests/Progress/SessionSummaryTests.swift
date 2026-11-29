import Foundation
import Testing
@testable import LabkiaCore

@Suite struct SessionSummaryTests {
    static let segments = ScriptSegmenter.segment("Uno dos tres. Cuatro cinco seis.\n\nSiete ocho nueve. Diez once doce.")
    static let day: TimeInterval = 86_400
    static let start = Date(timeIntervalSince1970: 1_798_000_000)   // 2026-12-23, mediodía en México

    static func session(daysAgo: Double, hours: Double = 0, mode: SessionMode = .ensayo, cues: [(Int, Int, CueLevel, Double?)] = []) -> SessionCues {
        let s = SessionBuilder.session(startedAt: start.addingTimeInterval(-daysAgo * day + hours * 3600), mode: mode)
        let events = cues.map { segment, word, level, resume in
            CueEvent(id: UUID(), sessionID: s.id, t: 10, segmentStableID: segments[segment].stableID, segmentIndex: segment,
                     wordIndex: word, trigger: .silencio, silenceBefore: 1.2, maxLevel: level, resumed: resume != nil,
                     secondsToResume: resume)
        }
        return SessionCues(session: s, cues: events)
    }

    @Test func cuenta_pistas_por_segmento() {
        let today = Self.session(daysAgo: 0, cues: [(0, 1, .corta, 0.8), (0, 2, .corta, 0.5), (2, 0, .media, 1.0)])
        let summary = SessionSummary.build(session: today, history: [], segments: Self.segments)

        #expect(summary.segments.map(\.cueCount) == [2, 0, 1, 0])
        #expect(summary.segments.map(\.maxLevel) == [.corta, nil, .media, nil])
        #expect(summary.segments.map(\.stableID) == Self.segments.map(\.stableID))
        #expect(summary.sections.map(\.segmentIndices) == [[0, 1], [2, 3]])
        #expect(summary.sections.map(\.cueCount) == [2, 1])
    }

    @Test func marca_dominado_tras_dos_sesiones_sin_pistas_en_dias_distintos() throws {
        // Oración 2 (segment 1) sin pistas hoy y ayer: dominada. Sin pistas hoy y hoy temprano (mismo día): casi.
        let today = Self.session(daysAgo: 0)
        let yesterday = Self.session(daysAgo: 1)
        let earlierToday = Self.session(daysAgo: 0, hours: -2)
        let withYesterday = SessionSummary.build(session: today, history: [yesterday], segments: Self.segments)
        try #require(withYesterday.segments.count == 4)
        #expect(withYesterday.segments[1].mastery == .dominada)
        let sameDay = SessionSummary.build(session: today, history: [earlierToday], segments: Self.segments)
        #expect(sameDay.segments.dropFirst().first?.mastery == .casi)
        // Las sesiones de demostración y de práctica parcial no cuentan para dominar.
        let demo = Self.session(daysAgo: 1, mode: .demostracion)
        #expect(SessionSummary.build(session: today, history: [demo], segments: Self.segments).segments.dropFirst().first?.mastery == .casi)
        // Una pista ayer en esa oración impide dominarla con solo hoy.
        let stumbledYesterday = Self.session(daysAgo: 1, cues: [(1, 0, .corta, 0.6)])
        #expect(SessionSummary.build(session: today, history: [stumbledYesterday], segments: Self.segments).segments.dropFirst().first?.mastery == .casi)
    }

    @Test func marca_se_traba_con_pista_larga_en_la_ultima_sesion() {
        let today = Self.session(daysAgo: 0, cues: [(2, 1, .larga, 4.0), (3, 0, .corta, 0.4), (3, 2, .corta, 0.7)])
        let summary = SessionSummary.build(session: today, history: [Self.session(daysAgo: 1), Self.session(daysAgo: 2)],
                                           segments: Self.segments)
        #expect(summary.segments.map(\.mastery) == [.dominada, .dominada, .seTraba, .seTraba])   // 3: dos pistas
        let once = Self.session(daysAgo: 0, cues: [(2, 1, .corta, 0.6)])
        #expect(SessionSummary.build(session: once, history: [], segments: Self.segments).segments.dropFirst(2).first?.mastery == .casi)
    }

    @Test func lista_las_tres_palabras_con_mas_trabas_de_la_sesion() {
        let today = Self.session(daysAgo: 0, cues: [
            (0, 1, .corta, 0.5),    // 1 × 0.5 = 0.5
            (2, 1, .larga, 4.0),    // 3 × 4.0 = 12
            (3, 0, .media, nil),    // 2 × 5 (no retomó) = 10
            (1, 2, .corta, 1.0),    // 1
            (1, 2, .corta, 1.0),    // misma palabra: suma 2
        ])
        let top = SessionSummary.build(session: today, history: [], segments: Self.segments).topTrouble

        #expect(top.map { [$0.segmentIndex, $0.wordIndex] } == [[2, 1], [3, 0], [1, 2]])
        #expect(top.map(\.cueCount) == [1, 1, 2])
        #expect(top.map(\.severity) == [12, 10, 2])
        #expect(SessionSummary.build(session: Self.session(daysAgo: 0), history: [], segments: Self.segments).topTrouble.isEmpty)
    }
}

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
