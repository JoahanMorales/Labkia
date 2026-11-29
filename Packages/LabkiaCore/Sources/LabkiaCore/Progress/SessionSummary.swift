import Foundation

/// Qué tan dominada está una oración (paso 5, IDEA §4).
public enum SegmentMastery: String, Codable, Sendable {
    case dominada, casi, seTraba
}

/// Una sesión con sus pistas, para resumir y comparar con el historial.
public struct SessionCues: Sendable, Equatable {
    public var session: Session
    public var cues: [CueEvent]

    public init(session: Session, cues: [CueEvent]) {
        self.session = session
        self.cues = cues
    }
}

public struct SegmentSummary: Sendable, Equatable {
    public var segmentIndex: Int
    public var stableID: String
    public var cueCount: Int
    public var maxLevel: CueLevel?
    public var mastery: SegmentMastery
}

public struct SectionSummary: Sendable, Equatable {
    public var segmentIndices: [Int]
    public var cueCount: Int
}

/// Una palabra donde el usuario se trabó, con su gravedad (escalón × tiempo en retomar).
public struct TroublePoint: Sendable, Equatable {
    public var segmentIndex: Int
    public var wordIndex: Int
    public var cueCount: Int
    public var maxLevel: CueLevel
    public var severity: Double
}

public struct SessionSummaryResult: Sendable, Equatable {
    public var segments: [SegmentSummary]
    public var sections: [SectionSummary]
    /// Las 3 palabras con más trabas de la sesión, de la más grave a la menos grave.
    public var topTrouble: [TroublePoint]
}

/// El resumen al tocar Terminar (paso 5, IDEA §4).
///
/// - Se traba: en esta sesión necesitó la pista larga o tuvo 2 o más pistas.
/// - Casi: tuvo una pista corta o media en esta sesión, o aún no suma dos días limpios.
/// - Dominada: sin pistas en esa oración en sesiones de guion completo de al menos dos días distintos (esta incluida),
///   en la zona horaria de cada sesión, contando solo las sesiones que alcanzaron esa oración (en su versión del guion).
///   Las demostraciones y las prácticas parciales no cuentan.
/// - Puntos de traba: gravedad = escalón (corta 1, media 2, larga 3) × segundos hasta retomar (5 si no retomó),
///   sumada por palabra; los 3 más graves.
public enum SessionSummary {
    /// Segundos que cuenta una traba en la que no retomó.
    static let unresolvedSeconds = 5.0

    public static func build(session: SessionCues, history: [SessionCues], segments: [Segment],
                             segmentsByVersion: [UUID: [Segment]] = [:]) -> SessionSummaryResult {
        let fullScriptModes: Set<SessionMode> = [.ensayo, .ensayoGeneral]
        let countable = ([session] + history).filter { fullScriptModes.contains($0.session.mode) }

        let summaries = segments.map { segment -> SegmentSummary in
            let cuesNow = session.cues.filter { $0.segmentStableID == segment.stableID }
            let maxLevel = cuesNow.map(\.maxLevel).max()
            let mastery: SegmentMastery
            if maxLevel == .larga || cuesNow.count >= 2 {
                mastery = .seTraba
            } else if !cuesNow.isEmpty {
                mastery = .casi
            } else {
                let cleanDays = Set(countable.filter { past in
                    covered(segment.stableID, by: past, current: segments, versions: segmentsByVersion)
                        && !past.cues.contains { $0.segmentStableID == segment.stableID }
                }.map(dayKey))
                mastery = cleanDays.count >= 2 ? .dominada : .casi
            }
            return SegmentSummary(segmentIndex: segment.index, stableID: segment.stableID, cueCount: cuesNow.count,
                                  maxLevel: maxLevel, mastery: mastery)
        }

        var sections: [SectionSummary] = []
        for (segment, summary) in zip(segments, summaries) {
            if segment.isSectionStart || sections.isEmpty {
                sections.append(SectionSummary(segmentIndices: [], cueCount: 0))
            }
            sections[sections.count - 1].segmentIndices.append(segment.index)
            sections[sections.count - 1].cueCount += summary.cueCount
        }

        var points: [String: TroublePoint] = [:]
        for cue in session.cues {
            let key = "\(cue.segmentIndex)-\(cue.wordIndex)"
            let rank = Double(CueLevel.allCases.firstIndex(of: cue.maxLevel)! + 1)
            let weight = rank * (cue.resumed ? (cue.secondsToResume ?? unresolvedSeconds) : unresolvedSeconds)
            var point = points[key] ?? TroublePoint(segmentIndex: cue.segmentIndex, wordIndex: cue.wordIndex,
                                                    cueCount: 0, maxLevel: cue.maxLevel, severity: 0)
            point.cueCount += 1
            point.maxLevel = max(point.maxLevel, cue.maxLevel)
            point.severity += weight
            points[key] = point
        }
        let top = points.values.sorted {
            ($0.severity, -$0.segmentIndex, -$0.wordIndex) > ($1.severity, -$1.segmentIndex, -$1.wordIndex)
        }
        return SessionSummaryResult(segments: summaries, sections: sections, topTrouble: Array(top.prefix(3)))
    }

    /// Si una sesión ensayó completa esa oración: la oración existía en la versión que se ensayó (si se conoce) y el
    /// avance de la sesión (`completion`) llegó hasta su final. Una interrumpida sin dato de avance no cubre nada.
    static func covered(_ stableID: String, by entry: SessionCues, current: [Segment], versions: [UUID: [Segment]]) -> Bool {
        let script = versions[entry.session.scriptVersionID] ?? current
        guard let index = script.firstIndex(where: { $0.stableID == stableID }) else { return false }
        let completion: Double
        if let known = entry.session.completion {
            completion = known
        } else if entry.session.status == .completa {
            completion = 1
        } else {
            return false
        }
        let total = script.reduce(0) { $0 + $1.words.count }
        let end = script[...index].reduce(0) { $0 + $1.words.count }
        return total > 0 && Double(end) <= completion * Double(total) + 1e-9
    }

    /// El día calendario de una sesión en la zona horaria del usuario.
    static func dayKey(_ entry: SessionCues) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: entry.session.timeZoneID) ?? .current
        let parts = calendar.dateComponents([.year, .month, .day], from: entry.session.startedAt)
        return "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
    }
}
