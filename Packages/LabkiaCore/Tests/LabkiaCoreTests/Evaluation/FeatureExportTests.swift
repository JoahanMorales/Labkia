import Foundation
import Testing
@testable import LabkiaCore

@Suite struct FeatureExportTests {
    @Test func la_exportacion_de_senales_coincide_con_lo_que_ve_el_detector() async throws {
        let timeline = try FixtureLoader.pitchTimeline()
        let segments = ScriptSegmenter.segment(try FixtureLoader.text("scripts/pitch-labkia.txt"))
        let rows = try await FeatureExport.rows(for: timeline, segments: segments, session: "pitch", origin: .suite)
        let replay = try await TimelineReplayer.replay(timeline, segments: segments)

        // Las filas con pista son las trabas que da el motor: mismo instante, misma oración y palabra, etiqueta 1.
        let cued = rows.filter(\.cued)
        #expect(cued.map(\.t) == replay.cues.map(\.t))
        #expect(cued.map(\.segment) == replay.cues.map(\.segment))
        #expect(cued.map(\.word) == replay.cues.map(\.word))
        #expect(cued.count == 2 && cued.allSatisfy { $0.label == 1 })
        // La pausa natural del pitch también es un momento candidato: sin pista y con etiqueta 0.
        #expect(rows.contains { !$0.cued && $0.label == 0 })

        // Cada fila lleva lo que vio el detector: con esa entrada decide lo mismo y las señales salen de ella.
        let detector = DoubtDetector(config: .v0, rules: [SilenceRule(), StallRule()])
        for row in rows {
            #expect(row.input.now == row.t)
            #expect(detector.decide(row.input).shouldCue == row.cued)
            #expect(row.features == DoubtFeatures.compute(row.input, context: row.context))
            #expect(Set(row.features.keys) == Set(DoubtFeatures.names))
        }
        for (row, cue) in zip(cued, replay.cues) {
            let median = try #require(row.input.medianPause)
            #expect(abs(row.features["silencio_relativo"]! * median - cue.afterSilence) < 1e-9)
        }
        // La segunda pista llega después de la primera: la señal lo dice.
        #expect(cued.first?.features["segundos_desde_ultima_pista"] == 60)
        #expect((cued.last?.features["segundos_desde_ultima_pista"] ?? 60) < 60)

        // El CSV: encabezado con los nombres fijos de las señales y una línea por fila.
        let lines = FeatureExport.csv(rows).split(separator: "\n").map(String.init)
        #expect(lines.first == (["sesion", "origen", "t", "oracion", "palabra"] + DoubtFeatures.names
            + ["capas_1_2", "etiqueta"]).joined(separator: ","))
        #expect(lines.count == rows.count + 1)
        #expect(lines.dropFirst().allSatisfy { $0.hasPrefix("pitch,suite,") })
        #expect(lines.dropFirst().filter { $0.hasSuffix(",1,1") }.count == 2)
    }

    @Test func exporta_la_suite_entera_y_cada_traba_esperada_queda_con_etiqueta_1() async throws {
        let rows = try await FeatureExport.rows(folder: FixtureLoader.fixturesDirectory)
        let report = try await SuiteRunner.run(fixtures: FixtureLoader.fixturesDirectory)
        #expect(Set(rows.map(\.session)).isSuperset(of: report.entries.filter { $0.metrics.expected > 0 }.map(\.name)))
        #expect(rows.allSatisfy { $0.origin == .suite && $0.label != nil })
        for entry in report.entries {
            let mine = rows.filter { $0.session == entry.name }
            #expect(mine.filter(\.cued).count == entry.cues.count, "\(entry.name)")
            #expect(mine.filter { $0.cued && $0.label == 1 }.count == entry.metrics.expected - entry.metrics.missedCues,
                    "\(entry.name)")
        }
    }

    @Test func una_sesion_exportada_toma_la_etiqueta_de_sus_pistas() async throws {
        var timeline = try FixtureLoader.pitchTimeline()
        let segments = ScriptSegmenter.segment(try FixtureLoader.text("scripts/pitch-labkia.txt"))
        let replay = try await TimelineReplayer.replay(timeline, segments: segments)
        timeline.expected = []                                   // así sale del teléfono: nadie la ha etiquetado
        timeline.script = nil
        let labels: [CueLabel?] = [.sobraba, .necesaria]
        let cues = zip(replay.cues, labels).map { cue, label in
            ExportedCue(t: cue.t, segment: cue.segment, segmentStableID: segments[cue.segment].stableID, word: cue.word,
                        trigger: cue.trigger, silenceBefore: cue.afterSilence, maxLevel: cue.level, anticipated: false,
                        resumed: true, secondsToResume: 1, label: label, labelSource: .usuario)
        }
        let exported = ExportedTimeline(exportID: UUID(), engineVersion: LabkiaCore.engineVersion, detectorConfig: .v0,
                                        mode: .ensayo, status: .completa, offScriptMark: "•", segments: segments,
                                        cues: cues, timeline: timeline)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("labkia-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try JSONEncoder().encode(exported).write(to: folder.appendingPathComponent("sesion.json"))

        let output = folder.appendingPathComponent("salida.csv")
        let count = try await FeatureExport.write(folder: folder, to: output)
        let rows = try await FeatureExport.rows(folder: folder)
        #expect(count == rows.count)
        #expect(rows.allSatisfy { $0.origin == .real && $0.session == exported.exportID.uuidString.lowercased() })
        #expect(rows.filter(\.cued).map(\.label) == [0, 1])
        #expect(try String(contentsOf: output, encoding: .utf8) == FeatureExport.csv(rows))

        // Una pista sin respuesta no se usa para entrenar: etiqueta vacía.
        var unanswered = exported
        unanswered.cues[0].label = .sinRespuesta
        let blank = try await FeatureExport.rows(for: unanswered.timeline, segments: segments, session: "s", origin: .real,
                                                 labeledCues: unanswered.cues)
        #expect(blank.filter(\.cued).map(\.label) == [nil, 1])
        #expect(FeatureExport.csv(blank).split(separator: "\n").contains { $0.hasSuffix(",1,") })
    }
}
