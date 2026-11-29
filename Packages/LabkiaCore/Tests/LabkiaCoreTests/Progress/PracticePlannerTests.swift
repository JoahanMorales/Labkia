import Foundation
import Testing
@testable import LabkiaCore

@Suite struct PracticePlannerTests {
    static let segments = ScriptSegmenter.segment("Uno dos tres. Cuatro cinco seis. Siete ocho nueve. Diez once doce. Trece catorce.")
    static let today = Date(timeIntervalSince1970: 1_798_000_000)
    static let day: TimeInterval = 86_400

    static func spot(_ segment: Int, _ word: Int, count: Double, level: CueLevel = .corta, seconds: Double = 1,
                     daysAgo: Double = 1) -> TroubleSpot {
        TroubleSpot(scriptID: UUID(), segmentStableID: segments[segment].stableID, wordIndex: word, decayedCount: count,
                    typicalLevel: level, typicalSecondsToResume: seconds, lastSeen: today.addingTimeInterval(-daysAgo * day))
    }

    static func summary(_ mastery: [SegmentMastery]) -> SessionSummaryResult {
        SessionSummaryResult(segments: zip(segments, mastery).map {
            SegmentSummary(segmentIndex: $0.0.index, stableID: $0.0.stableID, cueCount: $0.1 == .seTraba ? 2 : 0,
                           maxLevel: nil, mastery: $0.1)
        }, sections: [], topTrouble: [])
    }

    @Test func lo_dificil_trae_los_tramos_en_rojo_con_la_oracion_anterior() {
        let plan = PracticePlanner.plan(kind: .loDificil, segments: Self.segments,
                                        summary: Self.summary([.seTraba, .dominada, .casi, .seTraba, .dominada]),
                                        spots: [], today: Self.today)
        #expect(plan.kind == .loDificil)
        #expect(plan.items.map(\.segmentIndex) == [0, 3])
        #expect(plan.items.map(\.contextSegmentIndex) == [nil, 2])
        #expect(plan.items.map(\.segmentStableID) == [Self.segments[0].stableID, Self.segments[3].stableID])
    }

    @Test func el_calentamiento_empieza_por_los_peores_puntos() {
        let spots = [Self.spot(1, 1, count: 1, seconds: 0.5), Self.spot(3, 0, count: 1.5, level: .larga, seconds: 4),
                     Self.spot(2, 2, count: 1.5, level: .media, seconds: 2)]
        let plan = PracticePlanner.plan(kind: .calentamiento, segments: Self.segments, summary: nil, spots: spots, today: Self.today)
        #expect(plan.items.map(\.segmentIndex) == [3, 2, 1])
        #expect(plan.items.map(\.wordIndex) == [0, 2, 1])
        #expect(plan.items.map(\.contextSegmentIndex) == [2, 1, 0])
    }

    @Test func reparte_los_puntos_debiles_hasta_la_fecha_de_presentacion() {
        let presentation = Self.today.addingTimeInterval(5 * Self.day)
        let spots = [Self.spot(3, 0, count: 1.7, daysAgo: 1),     // grave: vuelve cada día
                     Self.spot(2, 1, count: 1.2, daysAgo: 1),     // medio: cada 2 días, visto ayer → hoy no
                     Self.spot(1, 0, count: 0.6, daysAgo: 3)]     // leve: cada 3 días, visto hace 3 → hoy sí
        let plan = PracticePlanner.plan(kind: .haciaLaFecha, segments: Self.segments, summary: nil, spots: spots,
                                        today: Self.today, presentationDate: presentation)
        #expect(plan.kind == .haciaLaFecha)
        #expect(plan.items.map(\.segmentIndex) == [3, 1])
        #expect(plan.reason == "Faltan 5 días para tu presentación: hoy repasa 2 puntos.")
        // El día antes de la presentación toca ensayo general.
        let eve = PracticePlanner.plan(kind: .haciaLaFecha, segments: Self.segments, summary: nil, spots: spots,
                                       today: presentation.addingTimeInterval(-Self.day), presentationDate: presentation)
        #expect(eve.kind == .ensayoGeneral)
        #expect(eve.items.count == Self.segments.count)
    }

    @Test func lo_dominado_se_espacia_mas() {
        // El mismo punto: grave se repasa a 1 día de visto; leve aún no a 2 días.
        let severe = PracticePlanner.plan(kind: .haciaLaFecha, segments: Self.segments, summary: nil,
                                          spots: [Self.spot(1, 0, count: 1.8, daysAgo: 1)], today: Self.today,
                                          presentationDate: Self.today.addingTimeInterval(10 * Self.day))
        let light = PracticePlanner.plan(kind: .haciaLaFecha, segments: Self.segments, summary: nil,
                                         spots: [Self.spot(1, 0, count: 0.5, daysAgo: 2)], today: Self.today,
                                         presentationDate: Self.today.addingTimeInterval(10 * Self.day))
        #expect(severe.items.count == 1)
        #expect(light.items.isEmpty)
    }

    @Test func sin_puntos_debiles_devuelve_vacio() {
        let plan = PracticePlanner.plan(kind: .calentamiento, segments: Self.segments, summary: nil, spots: [], today: Self.today)
        #expect(plan.items.isEmpty)
        #expect(plan.reason == "Nada difícil por ahora: ensaya el guion completo.")
        let none = PracticePlanner.plan(kind: .loDificil, segments: Self.segments,
                                        summary: Self.summary(Array(repeating: .dominada, count: 5)), spots: [], today: Self.today)
        #expect(none.items.isEmpty)
    }
}
