import Foundation

/// Una pista de la sesión exportada, con su etiqueta más reciente (IDEA §5.3 etiquetas).
public struct ExportedCue: Codable, Sendable, Equatable {
    public var t: Double
    /// Índice en `ExportedTimeline.segments` (sale del id estable, no del índice guardado: las prácticas parciales
    /// renumeran sus oraciones).
    public var segment: Int
    public var segmentStableID: String
    public var word: Int
    public var trigger: CueTrigger
    public var silenceBefore: Double
    public var maxLevel: CueLevel
    public var anticipated: Bool
    public var resumed: Bool
    public var secondsToResume: Double?
    /// La etiqueta más reciente; nil si nadie la etiquetó.
    public var label: CueLabel?
    public var labelSource: CueLabelSource?

    public init(t: Double, segment: Int, segmentStableID: String, word: Int, trigger: CueTrigger, silenceBefore: Double,
                maxLevel: CueLevel, anticipated: Bool, resumed: Bool, secondsToResume: Double?, label: CueLabel?,
                labelSource: CueLabelSource?) {
        self.t = t
        self.segment = segment
        self.segmentStableID = segmentStableID
        self.word = word
        self.trigger = trigger
        self.silenceBefore = silenceBefore
        self.maxLevel = maxLevel
        self.anticipated = anticipated
        self.resumed = resumed
        self.secondsToResume = secondsToResume
        self.label = label
        self.labelSource = labelSource
    }
}

/// Una sesión redactada, lista para que el usuario la comparta con el equipo (`docs/data/DATA.md` §3.4).
///
/// Lleva el flujo medido (niveles cada 20 ms: no es audio), las palabras del guion y las muletillas tal cual, y
/// `offScriptMark` en lugar de cada palabra dicha fuera del guion. Con `segments` y `detectorConfig`,
/// `TimelineReplayer.replay(timeline, segments:config:)` da las mismas decisiones que la sesión original.
/// No lleva audio, ids del teléfono, títulos ni fechas absolutas.
public struct ExportedTimeline: Codable, Sendable, Equatable {
    public static let format = "labkia-timeline-export"
    public static let currentVersion = 1

    public var format: String
    public var version: Int
    /// Id nuevo, al azar: no se puede ligar con la sesión del teléfono.
    public var exportID: UUID
    public var engineVersion: String
    public var detectorConfig: DetectorConfig
    public var mode: SessionMode
    public var status: SessionStatus
    /// La marca que reemplaza cada palabra dicha fuera del guion.
    public var offScriptMark: String
    /// Las oraciones que se ensayaron (las de la práctica, si fue parcial).
    public var segments: [Segment]
    public var cues: [ExportedCue]
    /// `expected` va vacío: lo llena quien etiqueta las líneas (LBK-036) a partir de `cues`.
    public var timeline: Timeline

    public init(exportID: UUID, engineVersion: String, detectorConfig: DetectorConfig, mode: SessionMode,
                status: SessionStatus, offScriptMark: String, segments: [Segment], cues: [ExportedCue],
                timeline: Timeline) {
        format = Self.format
        version = Self.currentVersion
        self.exportID = exportID
        self.engineVersion = engineVersion
        self.detectorConfig = detectorConfig
        self.mode = mode
        self.status = status
        self.offScriptMark = offScriptMark
        self.segments = segments
        self.cues = cues
        self.timeline = timeline
    }
}

public enum ExportError: Error, Equatable {
    /// El interruptor "Ayudar a mejorar Labkia" está apagado.
    case consentRequired
    case sessionNotFound
    /// Demostración o sesión en curso.
    case notExportable
    case missingContext
    case missingScriptVersion
    /// Redactar habría cambiado lo que decide el motor; no se exporta (nunca se exporta sin redactar).
    case decisionsWouldChange
}

/// Convierte sesiones del diario (LBK-037) en líneas de tiempo para compartir, solo con permiso (IDEA §9).
///
/// - Nada sale del teléfono aquí: devuelve datos; la app los entrega a la hoja de compartir del sistema.
/// - Redacta con las mismas reglas del alineador: una palabra se queda si se parece a una del guion o es muletilla
///   (incluido "o sea"), o si pegada a la siguiente forma una del guion ("lab kia"). Las demás cambian por la marca,
///   que el alineador trata igual que a cualquier palabra fuera del guion.
/// - Antes de entregar, reproduce la sesión original y la redactada; si las decisiones no coinciden, no exporta.
public enum TimelineExporter {
    /// Las sesiones que se pueden exportar: ni demostraciones ni sesiones en curso. Las más recientes primero.
    public static func exportableSessions(store: any EventStore) async throws -> [Session] {
        try await store.sessions(scriptID: nil)
            .filter(isExportable)
            .sorted { $0.startedAt > $1.startedAt }
    }

    public static func isExportable(_ session: Session) -> Bool {
        session.mode != .demostracion && session.status != .enCurso
    }

    public static func export(sessionID: UUID, store: any EventStore, consent: Bool, segments: [Segment]? = nil,
                              exportID: UUID = UUID()) async throws -> ExportedTimeline {
        guard consent else { throw ExportError.consentRequired }
        guard let session = try await store.sessions(scriptID: nil).first(where: { $0.id == sessionID }) else {
            throw ExportError.sessionNotFound
        }
        guard isExportable(session) else { throw ExportError.notExportable }
        let records = try await store.records(sessionID: sessionID)
        guard let context = records.lazy.compactMap({ if case .sessionContext(let c) = $0 { c } else { nil } }).first
        else { throw ExportError.missingContext }
        let used: [Segment]
        if let segments {
            used = segments
        } else if let version = try await store.versions(scriptID: session.scriptID)
            .first(where: { $0.id == session.scriptVersionID }) {
            used = version.segments
        } else {
            throw ExportError.missingScriptVersion
        }

        let original = try await SessionJournal.timeline(for: sessionID, store: store)
        var (timeline, mark) = redact(original, segments: used)
        let before = try await TimelineReplayer.replay(original, segments: used, config: context.detectorConfig)
        let after = try await TimelineReplayer.replay(timeline, segments: used, config: context.detectorConfig)
        guard before.cues == after.cues, before.finalAlignment == after.finalAlignment else {
            throw ExportError.decisionsWouldChange
        }
        timeline.name = "export-\(exportID.uuidString.lowercased())"
        timeline.segments = used.count
        timeline.sectionStarts = used.filter(\.isSectionStart).map(\.index)

        return ExportedTimeline(exportID: exportID, engineVersion: context.engineVersion,
                                detectorConfig: context.detectorConfig, mode: session.mode, status: session.status,
                                offScriptMark: mark, segments: used, cues: cues(in: records, segments: used),
                                timeline: timeline)
    }

    public static func encode(_ export: ExportedTimeline) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(export)
    }

    // MARK: - Redacción

    /// La línea con cada palabra dicha fuera del guion cambiada por la marca (que también devuelve).
    /// Solo cambia el texto de las palabras: tiempos, provisional/final y niveles quedan igual.
    public static func redact(_ timeline: Timeline, segments: [Segment]) -> (timeline: Timeline, mark: String) {
        let vocabulary = Set(segments.flatMap(\.words))
        var cache: [String: Bool] = [:]
        func scriptLike(_ token: String) -> Bool {
            if let known = cache[token] { return known }
            let found = vocabulary.contains(token) || vocabulary.contains { ScriptAligner.similar($0, token) }
            cache[token] = found
            return found
        }
        let mark = offScriptMark(avoiding: scriptLike)

        struct Token { let event: Int; let position: Int; let spokenAt: Double; let normalized: String }
        var raw: [Int: [Substring]] = [:]
        var tokens: [Token] = []
        for (e, event) in timeline.events.enumerated() {
            guard case .word(let word) = event else { continue }
            let parts = word.text.split(whereSeparator: \.isWhitespace)
            raw[e] = parts
            for (p, part) in parts.enumerated() {
                tokens.append(Token(event: e, position: p, spokenAt: word.spokenAt,
                                    normalized: TextNormalization.normalize(String(part))))
            }
        }
        tokens.sort { ($0.spokenAt, $0.event, $0.position) < ($1.spokenAt, $1.event, $1.position) }

        var keep = tokens.map { $0.normalized.isEmpty || scriptLike($0.normalized) || isFiller($0.normalized) }
        // Lo que el alineador junta con lo que sigue: "o sea" y una palabra partida ("lab kia" → "labkia").
        // Unas cuantas posiciones adelante, porque provisionales y finales de la misma palabra van juntas.
        let window = 4
        for i in tokens.indices where !keep[i] || tokens[i].normalized == "o" {
            for j in (i + 1)..<min(i + window, tokens.count) {
                let a = tokens[i].normalized, b = tokens[j].normalized
                if (a == "o" && b == "sea") || (!keep[i] && !a.isEmpty && !b.isEmpty && scriptLike(a + b)) {
                    keep[i] = true
                    keep[j] = true
                }
            }
        }

        var replaced = raw.mapValues { $0.map(String.init) }
        for (i, token) in tokens.enumerated() where !keep[i] { replaced[token.event]?[token.position] = mark }
        var out = timeline
        out.events = timeline.events.enumerated().map { e, event in
            guard case .word(var word) = event, let parts = replaced[e] else { return event }
            word.text = parts.joined(separator: " ")
            return .word(word)
        }
        return (out, mark)
    }

    /// Una palabra de tres letras que no está en el guion ni es muletilla: el alineador la trata como cualquier palabra
    /// fuera del guion (las de menos de 4 letras solo coinciden si son idénticas).
    static func offScriptMark(avoiding scriptLike: (String) -> Bool) -> String {
        let letters = Array("zqxjkwy")
        for a in letters { for b in letters { for c in letters {
            let candidate = String([a, b, c])
            if !scriptLike(candidate), !isFiller(candidate) { return candidate }
        } } }
        return "zqx"
    }

    /// Las mismas muletillas que cuenta el alineador (`ScriptAligner.isFiller`, sin el caso "o sea").
    static func isFiller(_ token: String) -> Bool {
        if ScriptAligner.fillerWords.contains(token) { return true }
        let collapsed = token.reduce(into: "") { if $0.last != $1 { $0.append($1) } }
        return ["eh", "e", "em", "m", "ah", "a", "hm", "mh", "uh"].contains(collapsed) && token.count >= 2
    }

    // MARK: - Pistas

    static func cues(in records: [Record], segments: [Segment]) -> [ExportedCue] {
        var latest: [UUID: CueLabelEvent] = [:]
        for case .cueLabel(let label) in records {
            if let current = latest[label.cueEventID], current.createdAt > label.createdAt { continue }
            latest[label.cueEventID] = label
        }
        let index = Dictionary(segments.map { ($0.stableID, $0.index) }, uniquingKeysWith: { first, _ in first })
        return records
            .compactMap { if case .cueEvent(let cue) = $0 { cue } else { nil } }
            .sorted { $0.t < $1.t }
            .compactMap { cue in
                guard let segment = index[cue.segmentStableID] else { return nil }
                let label = latest[cue.id]
                return ExportedCue(t: cue.t, segment: segment, segmentStableID: cue.segmentStableID, word: cue.wordIndex,
                                   trigger: cue.trigger, silenceBefore: cue.silenceBefore, maxLevel: cue.maxLevel,
                                   anticipated: cue.anticipated, resumed: cue.resumed,
                                   secondsToResume: cue.secondsToResume, label: label?.label,
                                   labelSource: label?.source)
            }
    }
}
