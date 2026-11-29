import Foundation
import Testing
@testable import LabkiaCore

@Suite struct AdaptiveTests {
    static let script = UUID()
    static let covered: Set<String> = ["sopla-0", "precios-0", "otra-0"]
    static let start = Date(timeIntervalSince1970: 1_798_000_000)

    struct Run { let session: Session; let cues: [CueEvent] }

    static func session(day: Int, mode: SessionMode = .ensayo, cues: [(String, Int, CueLevel, Double?)]) -> Run {
        let s = SessionBuilder.session(scriptID: script, startedAt: start.addingTimeInterval(Double(day) * 86_400), mode: mode)
        return Run(session: s, cues: cues.map { id, word, level, resume in
            CueEvent(id: UUID(), sessionID: s.id, t: 10, segmentStableID: id, segmentIndex: 0, wordIndex: word,
                     trigger: .silencio, silenceBefore: 1.1, maxLevel: level, resumed: resume != nil, secondsToResume: resume)
        })
    }

    static func apply(_ map: inout TroubleMap, _ run: Run, scriptID: UUID, covered: Set<String>, labels: [Record] = []) {
        map.update(session: run.session, cues: run.cues, scriptID: scriptID, covered: covered, labels: labels)
    }

    @Test func acumula_trabas_por_palabra_entre_sesiones() throws {
        var map = TroubleMap()
        Self.apply(&map, Self.session(day: 0, cues: [("sopla-0", 10, .corta, 0.8), ("precios-0", 0, .media, 1.5)]),
                   scriptID: Self.script, covered: Self.covered)
        Self.apply(&map, Self.session(day: 1, cues: [("sopla-0", 10, .corta, 0.6)]), scriptID: Self.script, covered: Self.covered)

        let spot = try #require(map.spots(scriptID: Self.script).first { $0.segmentStableID == "sopla-0" })
        #expect(spot.wordIndex == 10)
        #expect(spot.decayedCount == 1.5)                    // 1 × 0.5 + 1
        #expect(abs((spot.typicalSecondsToResume ?? 0) - 0.7) < 1e-9)
        #expect(spot.lastSeen == Self.start.addingTimeInterval(86_400))
        #expect(map.spots(scriptID: Self.script).count == 2)
        // La demostración no cuenta.
        Self.apply(&map, Self.session(day: 2, mode: .demostracion, cues: [("otra-0", 3, .larga, nil)]),
                   scriptID: Self.script, covered: Self.covered)
        #expect(map.spots(scriptID: Self.script).count == 2)
    }

    @Test func olvida_a_la_mitad_cada_sesion_sin_traba() throws {
        var map = TroubleMap()
        Self.apply(&map, Self.session(day: 0, cues: [("sopla-0", 10, .corta, 0.8)]), scriptID: Self.script, covered: Self.covered)
        Self.apply(&map, Self.session(day: 1, cues: []), scriptID: Self.script, covered: Self.covered)
        Self.apply(&map, Self.session(day: 2, cues: []), scriptID: Self.script, covered: Self.covered)
        #expect(map.spots(scriptID: Self.script).first?.decayedCount == 0.25)
        #expect(map.prior(scriptID: Self.script, segmentStableID: "sopla-0", wordIndex: 10).isNeutral)
        // Una práctica que no ensayó esa oración no la hace olvidar.
        var partial = TroubleMap()
        Self.apply(&partial, Self.session(day: 0, cues: [("sopla-0", 10, .corta, 0.8)]), scriptID: Self.script, covered: Self.covered)
        Self.apply(&partial, Self.session(day: 1, mode: .loDificil, cues: []), scriptID: Self.script, covered: ["precios-0"])
        #expect(partial.spots(scriptID: Self.script).first?.decayedCount == 1)
        // "Sobraba" del usuario resta.
        let s = Self.session(day: 0, cues: [("sopla-0", 10, .corta, 0.2)])
        let label = Record.cueLabel(CueLabelEvent(id: UUID(), cueEventID: s.cues[0].id, sessionID: s.session.id,
                                                  source: .usuario, label: .sobraba, createdAt: Self.start))
        var labeled = TroubleMap()
        Self.apply(&labeled, s, scriptID: Self.script, covered: Self.covered, labels: [label])
        #expect(labeled.prior(scriptID: Self.script, segmentStableID: "sopla-0", wordIndex: 10).isNeutral)
    }

    @Test func baja_el_umbral_donde_ya_te_trabaste_con_tope_del_40_por_ciento() {
        var map = TroubleMap()
        Self.apply(&map, Self.session(day: 0, cues: [("sopla-0", 10, .corta, 0.8)]), scriptID: Self.script, covered: Self.covered)
        let once = map.prior(scriptID: Self.script, segmentStableID: "sopla-0", wordIndex: 10)
        #expect(abs(once.thresholdFactor - 0.8) < 1e-9)
        for day in 1...5 {
            Self.apply(&map, Self.session(day: day, cues: [("sopla-0", 10, .corta, 0.8)]), scriptID: Self.script, covered: Self.covered)
        }
        let many = map.prior(scriptID: Self.script, segmentStableID: "sopla-0", wordIndex: 10)
        #expect(abs(many.thresholdFactor - 0.6) < 1e-9)
        #expect(many.adjustedThreshold(1.0, config: .v0) == 0.6)
        // Solo en esa palabra: la de al lado no cambia.
        #expect(map.prior(scriptID: Self.script, segmentStableID: "sopla-0", wordIndex: 11).isNeutral)
        #expect(map.provider(scriptID: Self.script)("sopla-0", 10) == many)
    }

    @Test func empieza_en_media_si_la_corta_nunca_basto_ahi() {
        var map = TroubleMap()
        Self.apply(&map, Self.session(day: 0, cues: [("precios-0", 0, .media, 1.5)]), scriptID: Self.script, covered: Self.covered)
        #expect(map.prior(scriptID: Self.script, segmentStableID: "precios-0", wordIndex: 0).startLevel == .corta)
        Self.apply(&map, Self.session(day: 1, cues: [("precios-0", 0, .larga, 3.0)]), scriptID: Self.script, covered: Self.covered)
        #expect(map.prior(scriptID: Self.script, segmentStableID: "precios-0", wordIndex: 0).startLevel == .media)
        // Si la corta vuelve a bastar, se regresa a la corta.
        Self.apply(&map, Self.session(day: 2, cues: [("precios-0", 0, .corta, 0.5)]), scriptID: Self.script, covered: Self.covered)
        #expect(map.prior(scriptID: Self.script, segmentStableID: "precios-0", wordIndex: 0).startLevel == .corta)
    }

    @Test func un_guion_nuevo_no_tiene_prior() {
        var map = TroubleMap()
        Self.apply(&map, Self.session(day: 0, cues: [("sopla-0", 10, .larga, nil)]), scriptID: Self.script, covered: Self.covered)
        #expect(map.prior(scriptID: UUID(), segmentStableID: "sopla-0", wordIndex: 10).isNeutral)
        // Una oración editada tiene otro id estable: empieza de cero.
        #expect(map.prior(scriptID: Self.script, segmentStableID: "sopla-editada-0", wordIndex: 10).isNeutral)
        #expect(TroubleMap().spots(scriptID: Self.script).isEmpty)
    }
}
