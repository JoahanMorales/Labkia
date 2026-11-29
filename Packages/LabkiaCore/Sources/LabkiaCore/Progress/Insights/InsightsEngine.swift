import Foundation

/// Calor de una palabra del guion: cuántas trabas tuvo en las últimas sesiones.
public struct WordHeat: Sendable, Equatable {
    public var segmentIndex: Int
    public var wordIndex: Int
    public var cues: Int
}

/// El análisis completo para el tablero (IDEA §5.4). `insights` es el contrato; lo demás es del tablero.
public struct InsightsReport: Sendable, Equatable {
    public var insights: Insights
    public var heat: [WordHeat]
    /// Muletillas por minuto en todas las sesiones; nil si no hay minutos medidos.
    public var fillersPerMinute: Double?
    /// Puntos (oración estable, palabra) que en la última sesión que los ensayó no necesitaron pista.
    public var improvingWithoutHelp: Set<String>

    public static let empty = InsightsReport(insights: .empty, heat: [], fillersPerMinute: nil, improvingWithoutHelp: [])
}

/// El análisis entre sesiones (IDEA §5.4). Todo sale de los hechos guardados; sin sesiones dice "sin datos".
///
/// - Puntos de traba: los de la capa 2 (`TroubleMap`), ordenados por gravedad = trabas con olvido × escalón típico ×
///   segundos típicos hasta retomar (5 s si no hay dato).
/// - Mapa de calor: trabas por palabra en las últimas 5 sesiones.
/// - Patrones: transiciones entre secciones, inicio de oración o media idea, si son al menos 2 y el 40 % de las trabas.
/// - Preparación: fracción de oraciones dominadas (`SessionSummary` de la última sesión), puntos abiertos, último
///   ensayo general y días para la presentación. Las demostraciones nunca cuentan.
public enum InsightsEngine {
    static let recentSessions = 5
    static let unresolvedSeconds = 5.0

    public static func analyze(scriptID: UUID, segments: [Segment], sessions: [SessionCues], today: Date,
                               presentationDate: Date? = nil, config: DetectorConfig = .v0) -> InsightsReport {
        let real = sessions.filter { $0.session.mode != .demostracion }.sorted { $0.session.startedAt < $1.session.startedAt }
        guard !real.isEmpty else { return .empty }
        let fullScript: Set<SessionMode> = [.ensayo, .ensayoGeneral]
        let allIDs = Set(segments.map(\.stableID))
        let indexOf = Dictionary(segments.map { ($0.stableID, $0.index) }, uniquingKeysWith: { first, _ in first })

        var map = TroubleMap(config: config)
        for entry in real {
            let covered = fullScript.contains(entry.session.mode) ? allIDs : Set(entry.cues.map(\.segmentStableID))
            map.update(session: entry.session, cues: entry.cues, scriptID: scriptID, covered: covered)
        }
        let spots = map.spots(scriptID: scriptID).sorted { severity($0) > severity($1) }

        var heatCounts: [String: (Int, Int, Int)] = [:]
        for entry in real.suffix(recentSessions) {
            for cue in entry.cues {
                guard let segment = indexOf[cue.segmentStableID] else { continue }
                let key = "\(segment)#\(cue.wordIndex)"
                let current = heatCounts[key] ?? (segment, cue.wordIndex, 0)
                heatCounts[key] = (current.0, current.1, current.2 + 1)
            }
        }
        let heat = heatCounts.values.map { WordHeat(segmentIndex: $0.0, wordIndex: $0.1, cues: $0.2) }
            .sorted { ($0.segmentIndex, $0.wordIndex) < ($1.segmentIndex, $1.wordIndex) }

        let trend = real.map { TrendPoint(sessionID: $0.session.id, date: $0.session.startedAt, cueCount: $0.cues.count) }

        var improving: Set<String> = []
        for spot in spots {
            let key = "\(spot.segmentStableID)#\(spot.wordIndex)"
            if let latest = real.last(where: { fullScript.contains($0.session.mode) }),
               !latest.cues.contains(where: { $0.segmentStableID == spot.segmentStableID && $0.wordIndex == spot.wordIndex }) {
                improving.insert(key)
            }
        }

        let minutes = real.compactMap { entry in entry.session.endedAt.map { $0.timeIntervalSince(entry.session.startedAt) / 60 } }
            .reduce(0, +)
        let fillers = real.reduce(0) { $0 + $1.session.fillerCount }

        var readiness: Readiness?
        if let latestIndex = real.lastIndex(where: { fullScript.contains($0.session.mode) }) {
            let latest = real[latestIndex]
            var history = real
            history.remove(at: latestIndex)
            let summary = SessionSummary.build(session: latest, history: history, segments: segments)
            let mastered = summary.segments.filter { $0.mastery == .dominada }.count
            readiness = Readiness(masteredFraction: segments.isEmpty ? 0 : Double(mastered) / Double(segments.count),
                                  openSpots: spots.filter { $0.decayedCount >= 1 - 1e-9 }.count,
                                  lastGeneralRehearsal: real.last { $0.session.mode == .ensayoGeneral }?.session.startedAt,
                                  daysToPresentation: presentationDate.map {
                                      days(from: today, to: $0, timeZone: latest.session.timeZoneID)
                                  })
        }

        let insights = Insights(hasData: true, troubleSpots: spots,
                                patterns: patterns(real.flatMap(\.cues), segments: segments, indexOf: indexOf),
                                trend: trend, readiness: readiness)
        return InsightsReport(insights: insights, heat: heat, fillersPerMinute: minutes > 0 ? Double(fillers) / minutes : nil,
                              improvingWithoutHelp: improving)
    }

    static func severity(_ spot: TroubleSpot) -> Double {
        let rank = Double(CueLevel.allCases.firstIndex(of: spot.typicalLevel)! + 1)
        return spot.decayedCount * rank * (spot.typicalSecondsToResume ?? unresolvedSeconds)
    }

    static func patterns(_ cues: [CueEvent], segments: [Segment], indexOf: [String: Int]) -> [InsightPattern] {
        guard !cues.isEmpty else { return [] }
        var counts: [String: Int] = ["transiciones": 0, "inicioDeOracion": 0, "mediaIdea": 0]
        for cue in cues {
            let isSectionStart = indexOf[cue.segmentStableID].map { segments[$0].isSectionStart } ?? false
            if cue.wordIndex == 0 && isSectionStart { counts["transiciones", default: 0] += 1 }
            else if cue.wordIndex == 0 { counts["inicioDeOracion", default: 0] += 1 }
            else { counts["mediaIdea", default: 0] += 1 }
        }
        let phrases = ["transiciones": "al cambiar de sección", "inicioDeOracion": "al empezar una oración",
                       "mediaIdea": "a media idea"]
        let total = cues.count
        return counts.filter { $0.value >= 2 && Double($0.value) >= 0.4 * Double(total) }
            .sorted { ($0.value, $0.key) > ($1.value, $1.key) }
            .map { InsightPattern(kind: $0.key, message: "Te trabas más \(phrases[$0.key]!): \($0.value) de tus \(total) trabas.",
                                  count: $0.value, total: total) }
    }

    static func days(from start: Date, to end: Date, timeZone: String) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: timeZone) ?? .current
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: end)).day ?? 0
    }
}
