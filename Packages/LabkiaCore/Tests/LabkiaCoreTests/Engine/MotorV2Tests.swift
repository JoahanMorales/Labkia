import Foundation
import Testing
@testable import LabkiaCore

/// Motor v2 (`docs/research/2026-12-04-motor-v2.md` §3): cada cambio va detrás de un campo de `DetectorConfig` que en
/// `v0` y `v1` conserva el comportamiento de antes.
@Suite struct MotorV2Tests {
    typealias E = EngineTests

    // MARK: v0 y v1 no cambian

    /// Todas las salidas del motor en una línea por salida: instante, tipo, oración, palabra y escalón.
    static func fingerprint(_ outputs: [(Double, EngineOutput)]) -> [String] {
        outputs.map { t, output in
            let time = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), t)
            if case .cue(let cue, let decision) = output {
                return "\(time) cue \(cue.segmentIndex) \(cue.startWord) \(cue.wordCount) \(cue.level.rawValue) "
                    + "\(decision.trigger?.rawValue ?? "-")"
            }
            if case .cancelled(let cue) = output { return "\(time) cancelled \(cue.segmentIndex) \(cue.startWord)" }
            if case .advanced(let state) = output { return "\(time) advanced \(state.segmentIndex) \(state.wordIndex)" }
            return "\(time) otra"
        }
    }

    /// FNV-1a de 64 bits: estable entre corridas y plataformas (`hashValue` no lo es).
    static func fnv(_ lines: [String]) -> String {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in lines.joined(separator: "\n").utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        return String(hash, radix: 16)
    }

    /// Las líneas de tiempo de `Fixtures/timelines` y `Fixtures/eval`, más las sintéticas de `CueCalmTests`.
    static func allRuns(_ config: DetectorConfig) async throws -> [String] {
        var lines: [String] = []
        let repository = FixtureLoader.fixturesDirectory.deletingLastPathComponent()
        for folder in ["timelines", "eval"] {
            let directory = FixtureLoader.url(folder)
            let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
                .filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
            for file in files {
                let timeline = try JSONDecoder().decode(Timeline.self, from: Data(contentsOf: file))
                guard let script = timeline.script else { continue }
                let segments = ScriptSegmenter.segment(
                    try String(contentsOf: repository.appendingPathComponent(script), encoding: .utf8))
                let priors = TimelineReplayer.priorProvider(for: timeline, segments: segments, config: config)
                let engine = RehearsalEngine(segments: segments, speaker: FakeCueSpeaker(), config: config, priors: priors)
                lines.append("# \(folder)/\(file.lastPathComponent)")
                lines += fingerprint(try await E.run(engine, timeline.events))
            }
        }
        let start = CueCalmTests.silenceStart
        let synthetic: [[SpeechScript.Step]] = [
            SpeechScript.words("uno dos tres") + [.pause(6)],
            SpeechScript.words("uno dos tres") + [.pause(5.1 - start), .word("eh"), .pause(2)],
            SpeechScript.words("uno dos tres") + [.pause(CueCalmTests.cortaAt + 0.02 - start), .noiseLevel(0.6, 0.15), .pause(3)],
            SpeechScript.words("uno dos tres") + [.pause(5.1 - start), .noiseLevel(0.6, 0.15), .pause(3)],
            SpeechScript.words("uno dos tres") + [.pause(1.2)] + SpeechScript.words("cuatro cinco") + [.pause(8)],
            SpeechScript.words("uno dos tres") + [.pause(5.1 - start), .word("eh")]
                + SpeechScript.words("cuatro cinco seis siete ocho nueve diez once doce trece") + [.pause(9)],
        ]
        for (n, steps) in synthetic.enumerated() {
            let engine = RehearsalEngine(segments: E.segments, speaker: FakeCueSpeaker(), config: config)
            lines.append("# sintética \(n)")
            lines += fingerprint(try await E.run(engine, SpeechScript(steps: steps).events()))
        }
        return lines
    }

    @Test func v0_y_v1_deciden_exactamente_igual_que_antes_del_motor_v2() async throws {
        // Huellas tomadas con el motor de `main` (bfe2779), antes de cualquier cambio de v2.
        let v0 = try await Self.allRuns(.v0)
        let v1 = try await Self.allRuns(.v1)
        #expect(Self.fnv(v0) == "1fa3ddd421295f0b", "v0: \(v0.count) líneas · \(Self.fnv(v0))")
        #expect(Self.fnv(v1) == "8a835e8c3fcac39f", "v1: \(v1.count) líneas · \(Self.fnv(v1))")
    }
}
