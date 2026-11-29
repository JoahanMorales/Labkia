import Foundation

/// El resultado de una línea de tiempo de la suite.
public struct SuiteEntry: Sendable, Equatable {
    public var name: String
    public var metrics: TimelineMetrics
    public var cues: [ReplayedCue]
    public var passed: Bool { metrics.extraCues == 0 && metrics.missedCues == 0 }
}

/// El reporte de toda la suite (IDEA §5.3 evaluación).
public struct SuiteReport: Sendable, Equatable {
    public var entries: [SuiteEntry]
    public var passed: Bool { !entries.isEmpty && entries.allSatisfy(\.passed) }
}

/// Corre todas las líneas de tiempo de `Fixtures/timelines/` y `Fixtures/eval/` por el motor y las compara con `expected`.
/// Ningún cambio de umbral entra sin correrla (IDEA §5.3); la integración continua la corre en cada PR.
public enum SuiteRunner {
    public static func run(fixtures: URL, config: DetectorConfig = .v0) async throws -> SuiteReport {
        let repository = fixtures.deletingLastPathComponent()
        var items: [(name: String, timeline: Timeline, segments: [Segment])] = []
        var scripts: [String: [Segment]] = [:]
        for folder in ["timelines", "eval"] {
            let directory = fixtures.appendingPathComponent(folder)
            let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
            for file in files.filter({ $0.pathExtension == "json" }).sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
                let timeline = try JSONDecoder().decode(Timeline.self, from: Data(contentsOf: file))
                guard let script = timeline.script else { continue }
                if scripts[script] == nil {
                    let text = try String(contentsOf: repository.appendingPathComponent(script), encoding: .utf8)
                    scripts[script] = ScriptSegmenter.segment(text)
                }
                items.append(("\(folder)/\(file.deletingPathExtension().lastPathComponent)", timeline, scripts[script]!))
            }
        }
        return try await run(items, config: config)
    }

    public static func run(_ timelines: [(name: String, timeline: Timeline, segments: [Segment])],
                           config: DetectorConfig = .v0) async throws -> SuiteReport {
        var entries: [SuiteEntry] = []
        for item in timelines {
            let result = try await TimelineReplayer.replay(item.timeline, segments: item.segments, config: config)
            entries.append(SuiteEntry(name: item.name, metrics: result.metrics, cues: result.cues))
        }
        return SuiteReport(entries: entries)
    }

    /// Una tabla legible: una fila por línea de tiempo y el total.
    public static func table(_ report: SuiteReport) -> String {
        var lines = ["línea de tiempo                       esperadas  de sobra  sin pista  retraso    resultado"]
        for entry in report.entries {
            let delay = entry.metrics.meanDelay.map { String(format: "%+.2f s", locale: Locale(identifier: "en_US_POSIX"), $0) } ?? "   —   "
            lines.append(entry.name.padding(toLength: 38, withPad: " ", startingAt: 0)
                + String(format: "%9d %9d %10d", entry.metrics.expected, entry.metrics.extraCues, entry.metrics.missedCues)
                + "  " + delay.padding(toLength: 10, withPad: " ", startingAt: 0) + (entry.passed ? "ok" : "FALLA"))
        }
        let extra = report.entries.reduce(0) { $0 + $1.metrics.extraCues }
        let missed = report.entries.reduce(0) { $0 + $1.metrics.missedCues }
        lines.append("total: \(report.entries.count) líneas, \(extra) de sobra, \(missed) sin pista · "
            + (report.passed ? "SUITE_OK" : "SUITE_FALLA"))
        return lines.joined(separator: "\n")
    }

    /// El reporte en JSON, para comparar dos versiones de `DetectorConfig`.
    public static func json(_ report: SuiteReport) throws -> String {
        let entries: [[String: Any]] = report.entries.map { entry in
            var row: [String: Any] = ["name": entry.name, "expected": entry.metrics.expected,
                                      "extraCues": entry.metrics.extraCues, "missedCues": entry.metrics.missedCues,
                                      "passed": entry.passed]
            if let delay = entry.metrics.meanDelay { row["meanDelay"] = delay }
            return row
        }
        let data = try JSONSerialization.data(withJSONObject: ["passed": report.passed, "entries": entries],
                                              options: [.prettyPrinted, .sortedKeys])
        return String(decoding: data, as: UTF8.self)
    }
}
