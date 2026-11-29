import Foundation
import Testing
@testable import LabkiaCore

@Suite struct InsightsTests {
    static let segments = ScriptSegmenter.segment("Uno dos tres cuatro. Cinco seis siete ocho.\n\nNueve diez once doce. Trece catorce quince.")
    static let script = UUID()
    static let start = Date(timeIntervalSince1970: 1_798_000_000)

    static func session(day: Int, minutes: Double = 3, fillers: Int = 0, mode: SessionMode = .ensayo,
                        cues: [(Int, Int, CueLevel, Double?)]) -> SessionCues {
        var s = SessionBuilder.session(scriptID: script, startedAt: start.addingTimeInterval(Double(day) * 86_400), mode: mode)
        s.endedAt = s.startedAt.addingTimeInterval(minutes * 60)
        s.fillerCount = fillers
        return SessionCues(session: s, cues: cues.map { seg, word, level, resume in
            CueEvent(id: UUID(), sessionID: s.id, t: 1, segmentStableID: segments[seg].stableID, segmentIndex: seg,
                     wordIndex: word, trigger: .silencio, silenceBefore: 1.2, maxLevel: level, resumed: resume != nil,
                     secondsToResume: resume)
        })
    }

    @Test func ordena_los_puntos_de_traba_por_gravedad() {
        let sessions = [
            Self.session(day: 0, cues: [(0, 2, .corta, 0.5), (2, 0, .larga, 4.0)]),
            Self.session(day: 1, cues: [(0, 2, .corta, 0.4), (2, 0, .media, 3.0), (3, 1, .corta, 0.5)]),
        ]
        let report = InsightsEngine.analyze(scriptID: Self.script, segments: Self.segments, sessions: sessions,
                                            today: Self.start.addingTimeInterval(2 * 86_400))
        let order = report.insights.troubleSpots.map { "\($0.segmentStableID == Self.segments[2].stableID ? 2 : ($0.segmentStableID == Self.segments[0].stableID ? 0 : 3)):\($0.wordIndex)" }
        #expect(order == ["2:0", "0:2", "3:1"])                  // larga y lenta > corta frecuente > corta una vez
        #expect(report.heat.contains(WordHeat(segmentIndex: 0, wordIndex: 2, cues: 2)))
    }

    @Test func detecta_que_las_transiciones_son_el_punto_debil() throws {
        // 5 de 8 trabas al inicio de una sección (oraciones 1 y 3, palabra 0).
        let sessions = [
            Self.session(day: 0, cues: [(2, 0, .corta, 1), (0, 0, .corta, 1), (1, 2, .corta, 1), (3, 1, .corta, 1)]),
            Self.session(day: 1, cues: [(2, 0, .media, 2), (2, 0, .corta, 1), (0, 0, .corta, 1), (1, 1, .corta, 1)]),
        ]
        let report = InsightsEngine.analyze(scriptID: Self.script, segments: Self.segments, sessions: sessions,
                                            today: Self.start.addingTimeInterval(2 * 86_400))
        let transitions = try #require(report.insights.patterns.first)
        #expect(transitions.kind == "transiciones")
        #expect(transitions.count == 5 && transitions.total == 8)
        #expect(transitions.message == "Te trabas más al cambiar de sección: 5 de tus 8 trabas.")
    }

    @Test func calcula_la_tendencia_de_trabas_por_sesion() {
        let sessions = [Self.session(day: 2, cues: [(1, 1, .corta, 1)]),
                        Self.session(day: 0, cues: [(0, 1, .corta, 1), (1, 1, .corta, 1), (2, 1, .corta, 1)]),
                        Self.session(day: 1, cues: [(0, 1, .corta, 1), (1, 1, .corta, 1)]),
                        Self.session(day: 1, mode: .demostracion, cues: [(0, 1, .larga, nil)])]
        let report = InsightsEngine.analyze(scriptID: Self.script, segments: Self.segments, sessions: sessions,
                                            today: Self.start.addingTimeInterval(3 * 86_400))
        #expect(report.insights.trend.map(\.cueCount) == [3, 2, 1])   // en orden de fecha, sin la demostración
        #expect(report.improvingWithoutHelp.contains("\(Self.segments[0].stableID)#1"))
    }

    @Test func cuenta_muletillas_por_minuto() {
        let sessions = [Self.session(day: 0, minutes: 3, fillers: 6, cues: []),
                        Self.session(day: 1, minutes: 2, fillers: 4, cues: [])]
        let report = InsightsEngine.analyze(scriptID: Self.script, segments: Self.segments, sessions: sessions,
                                            today: Self.start.addingTimeInterval(2 * 86_400),
                                            presentationDate: Self.start.addingTimeInterval(7 * 86_400))
        #expect(report.fillersPerMinute == 2)                     // 10 muletillas en 5 minutos
        #expect(report.insights.readiness?.daysToPresentation == 5)
        #expect(report.insights.readiness?.masteredFraction == 1)  // sin trabas en dos días: todo dominado
    }

    @Test func sin_sesiones_dice_sin_datos_en_vez_de_cero() {
        let report = InsightsEngine.analyze(scriptID: Self.script, segments: Self.segments, sessions: [],
                                            today: Self.start)
        #expect(!report.insights.hasData)
        #expect(report.insights.readiness == nil)
        #expect(report.fillersPerMinute == nil)
        #expect(report.heat.isEmpty && report.insights.trend.isEmpty && report.insights.patterns.isEmpty)
    }
}
