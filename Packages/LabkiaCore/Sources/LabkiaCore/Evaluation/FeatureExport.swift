import Foundation

/// Un momento candidato (silencio o atasco) con las señales de la capa 3, lo que decidieron las capas 1 + 2 y su
/// etiqueta. Es una fila del CSV con el que se entrena fuera de la app (`tools/model/`).
public struct FeatureRow: Sendable {
    public enum Origin: String, Sendable { case suite, real }

    /// Nombre de la línea de tiempo (suite) o id de exportación (sesión real): la unidad que se deja fuera al validar.
    public var session: String
    public var origin: Origin
    public var t: Double
    /// Dónde caería la pista (al final de una oración, el inicio de la siguiente).
    public var segment: Int
    public var word: Int
    /// Lo que vio el detector en ese instante y el contexto que le falta a `DoubtInput`.
    public var input: DoubtInput
    public var context: DoubtFeatures.Context
    public var features: [String: Double]
    /// Si las capas 1 + 2 dieron pista ahí.
    public var cued: Bool
    /// 1 = traba, 0 = no era traba, nil = pista que nadie etiquetó.
    public var label: Int?
}

/// Exporta las señales de `DoubtFeatures` de cada momento candidato (IDEA §5.3 capa 3, LBK-036).
///
/// - Reproduce la línea por `RehearsalEngine` con una regla que anota cada `DoubtInput` que recibe el detector: las
///   señales salen de la misma entrada con la que decidió, no de un cálculo aparte.
/// - Los momentos candidatos son los que guarda `SessionRecorder`: uno por episodio de silencio de al menos
///   `candidateMinSilenceSeconds` o atasco, con o sin pista.
/// - Etiqueta: 1 si la línea espera una traba ahí (`expected`); si no, la etiqueta de la pista exportada
///   ("necesaria" 1, "sobraba" 0, sin respuesta: vacía); un silencio sin pista y una pista de sobra de la suite, 0.
public enum FeatureExport {
    public static let columns = ["sesion", "origen", "t", "oracion", "palabra"] + DoubtFeatures.names
        + ["capas_1_2", "etiqueta"]

    public static func rows(for timeline: Timeline, segments: [Segment], config: DetectorConfig = .v0,
                            session: String, origin: FeatureRow.Origin,
                            labeledCues: [ExportedCue] = []) async throws -> [FeatureRow] {
        let probe = Probe()
        let store = InMemoryEventStore()
        let id = UUID()
        let recorder = SessionRecorder(store: store, clock: ManualClock(),
                                       session: Session(id: id, scriptID: id, scriptVersionID: id,
                                                        startedAt: Date(timeIntervalSince1970: 1_798_000_000),
                                                        timeZoneID: "America/Mexico_City"), config: config)
        let engine = RehearsalEngine(segments: segments, speaker: SilentSpeaker(), recorder: recorder, config: config,
                                     priors: TimelineReplayer.priorProvider(for: timeline, segments: segments, config: config),
                                     rules: [ProbeRule(probe: probe), StallRule()])
        var cueTimes: [Double] = []
        for event in timeline.events {
            let outputs: [EngineOutput]
            switch event {
            case .level(let frame): outputs = try await engine.process(frame)
            case .word(let word): outputs = try await engine.process(word)
            }
            for case .cue(_, let decision) in outputs { cueTimes.append(decision.t) }
        }
        if let last = timeline.events.last { try await engine.finish(at: last.t) }

        let inputs = probe.inputs
        let expected = Set(timeline.expected.map { Position(segment: $0.segment, word: $0.word) })
        var rows: [FeatureRow] = []
        for case .candidate(let candidate) in try await store.records(sessionID: id) {
            guard let input = inputs[candidate.decision.t] else { continue }
            let at = segments.first { $0.index == input.alignment.segmentIndex }
            let atEnd = at.map { input.alignment.wordIndex >= $0.words.count } ?? false
            let position = atEnd ? Position(segment: input.alignment.segmentIndex + 1, word: 0)
                : Position(segment: input.alignment.segmentIndex, word: input.alignment.wordIndex)
            let context = DoubtFeatures.Context(wordsInSegment: at?.words.count ?? 0,
                                                isSectionStart: at?.isSectionStart ?? false,
                                                secondsSinceLastCue: cueTimes.last { $0 < input.now }.map { input.now - $0 })
            let cued = candidate.decision.shouldCue
            var label: Int? = expected.contains(position) ? 1 : 0
            if label == 0, cued, origin == .real {
                let match = labeledCues.filter { $0.segment == position.segment && $0.word == position.word }
                    .min { abs($0.t - input.now) < abs($1.t - input.now) }
                switch match?.label {
                case .necesaria: label = 1
                case .sobraba: label = 0
                default: label = nil
                }
            }
            rows.append(FeatureRow(session: session, origin: origin, t: input.now, segment: position.segment,
                                   word: position.word, input: input, context: context,
                                   features: DoubtFeatures.compute(input, context: context), cued: cued, label: label))
        }
        return rows
    }

    /// Todas las líneas de `folder`, en orden de ruta: las exportadas con permiso (`ExportedTimeline`, origen "real",
    /// con su propia `detectorConfig`) y las de la suite (con `script`, relativo a la carpeta que contiene a `folder`).
    public static func rows(folder: URL, config: DetectorConfig = .v0) async throws -> [FeatureRow] {
        let repository = folder.deletingLastPathComponent()
        let files = (FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL } ?? [])
            .filter { $0.pathExtension == "json" }.sorted { $0.path < $1.path }
        var scripts: [String: [Segment]] = [:]
        var rows: [FeatureRow] = []
        for file in files {
            let data = try Data(contentsOf: file)
            if let exported = try? JSONDecoder().decode(ExportedTimeline.self, from: data),
               exported.format == ExportedTimeline.format {
                rows += try await self.rows(for: exported.timeline, segments: exported.segments,
                                            config: exported.detectorConfig,
                                            session: exported.exportID.uuidString.lowercased(), origin: .real,
                                            labeledCues: exported.cues)
            } else if let timeline = try? JSONDecoder().decode(Timeline.self, from: data), let script = timeline.script {
                if scripts[script] == nil {
                    let text = try String(contentsOf: repository.appendingPathComponent(script), encoding: .utf8)
                    scripts[script] = ScriptSegmenter.segment(text)
                }
                let name = file.deletingPathExtension().path.dropFirst(folder.path.count + 1)
                rows += try await self.rows(for: timeline, segments: scripts[script] ?? [], config: config,
                                            session: String(name), origin: .suite)
            }
        }
        return rows
    }

    /// Lo que hace `labkia-eval --features salida.csv carpeta/`. Devuelve cuántas filas escribió.
    @discardableResult
    public static func write(folder: URL, to output: URL, config: DetectorConfig = .v0) async throws -> Int {
        let rows = try await rows(folder: folder, config: config)
        try Data(csv(rows).utf8).write(to: output)
        return rows.count
    }

    public static func csv(_ rows: [FeatureRow]) -> String {
        var lines = [columns.joined(separator: ",")]
        for row in rows {
            let fields = [row.session.replacingOccurrences(of: ",", with: " "), row.origin.rawValue, "\(row.t)",
                          "\(row.segment)", "\(row.word)"]
                + DoubtFeatures.names.map { "\(row.features[$0] ?? 0)" }
                + [row.cued ? "1" : "0", row.label.map(String.init) ?? ""]
            lines.append(fields.joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    private struct Position: Hashable {
        var segment: Int
        var word: Int
    }
}

/// Anota cada entrada que recibe el detector, por instante.
/// `@unchecked Sendable`: el estado mutable está protegido por `lock` (el paquete soporta macOS 14, donde
/// `Synchronization.Mutex` no existe); `DoubtRule.evaluate` es síncrona, así que no puede ser un actor.
private final class Probe: @unchecked Sendable {
    private let lock = NSLock()
    private var seen: [Double: DoubtInput] = [:]

    func record(_ input: DoubtInput) {
        lock.lock(); defer { lock.unlock() }
        seen[input.now] = input
    }

    var inputs: [Double: DoubtInput] {
        lock.lock(); defer { lock.unlock() }
        return seen
    }
}

/// La regla de silencio de siempre, que además anota lo que vio.
private struct ProbeRule: DoubtRule {
    let probe: Probe
    let rule = SilenceRule()

    func evaluate(_ input: DoubtInput, config: DetectorConfig) -> DoubtDecision {
        probe.record(input)
        return rule.evaluate(input, config: config)
    }
}
