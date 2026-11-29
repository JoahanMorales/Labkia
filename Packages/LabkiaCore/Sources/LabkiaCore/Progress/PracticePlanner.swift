import Foundation

/// Arma sesiones de práctica (paso 6, IDEA §4 y §5.4).
///
/// - Lo difícil: las oraciones que "se traban" en el resumen, en orden del guion, cada una con la anterior de contexto.
/// - Calentamiento: los peores puntos primero (gravedad = trabas con olvido × escalón × segundos hasta retomar),
///   hasta `warmupItems`, cada uno con la oración anterior.
/// - Hacia la fecha: repetición espaciada. Un punto grave (≥ 1.5) vuelve cada día, uno medio (≥ 1) cada 2 días, uno
///   leve cada 3; toca hoy si ya pasó su intervalo desde la última vez. El día antes de la presentación: ensayo general.
/// - Ensayo general: todo el guion sin pistas anticipadas (el motor usa el prior neutro), para medir si ya lo dominas solo.
public enum PracticePlanner {
    static let warmupItems = 6

    /// Gravedad de un punto (la misma fórmula que el análisis, LBK-031).
    static func severity(_ spot: TroubleSpot) -> Double {
        Double(CueLevel.allCases.firstIndex(of: spot.typicalLevel)! + 1) * spot.decayedCount * (spot.typicalSecondsToResume ?? 5)
    }

    /// Días calendario entre dos fechas en la zona del usuario.
    static func days(from start: Date, to end: Date, timeZone: String) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: timeZone) ?? .current
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: end)).day ?? 0
    }

    public static func plan(kind: PracticeKind, segments: [Segment], summary: SessionSummaryResult?, spots: [TroubleSpot],
                            today: Date, presentationDate: Date? = nil,
                            timeZone: String = "America/Mexico_City") -> PracticePlan {
        let indexOf = Dictionary(segments.map { ($0.stableID, $0.index) }, uniquingKeysWith: { first, _ in first })
        func item(_ stableID: String, word: Int?) -> PracticeItem? {
            guard let index = indexOf[stableID] else { return nil }
            return PracticeItem(segmentIndex: index, segmentStableID: stableID, wordIndex: word,
                                contextSegmentIndex: index > 0 ? index - 1 : nil)
        }
        let empty = "Nada difícil por ahora: ensaya el guion completo."

        switch kind {
        case .loDificil:
            let items = (summary?.segments ?? []).filter { $0.mastery == .seTraba }.compactMap { item($0.stableID, word: nil) }
                .sorted { $0.segmentIndex < $1.segmentIndex }
            return PracticePlan(id: UUID(), kind: kind, items: items,
                                reason: items.isEmpty ? empty : "Solo las oraciones donde te trabas, con la anterior de contexto.",
                                suggestedDate: today)
        case .calentamiento:
            let items = spots.sorted { severity($0) > severity($1) }.prefix(warmupItems)
                .compactMap { item($0.segmentStableID, word: $0.wordIndex) }
            return PracticePlan(id: UUID(), kind: kind, items: items,
                                reason: items.isEmpty ? empty : "Tus peores puntos primero, unos 5 minutos.", suggestedDate: today)
        case .haciaLaFecha:
            let remaining = presentationDate.map { days(from: today, to: $0, timeZone: timeZone) }
            if remaining == 1 { return plan(kind: .ensayoGeneral, segments: segments, summary: summary, spots: spots, today: today) }
            let due = spots.filter { spot in
                let interval = spot.decayedCount >= 1.5 - 1e-9 ? 1 : (spot.decayedCount >= 1 - 1e-9 ? 2 : 3)
                return days(from: spot.lastSeen, to: today, timeZone: timeZone) >= interval
            }
            let items = due.sorted { severity($0) > severity($1) }
                .compactMap { item($0.segmentStableID, word: $0.wordIndex) }
            let reason: String
            if items.isEmpty { reason = empty }
            else if let remaining { reason = "Faltan \(remaining) días para tu presentación: hoy repasa \(items.count) puntos." }
            else { reason = "Hoy repasa \(items.count) puntos." }
            return PracticePlan(id: UUID(), kind: kind, items: items, reason: reason, suggestedDate: today)
        case .ensayoGeneral:
            let items = segments.map { PracticeItem(segmentIndex: $0.index, segmentStableID: $0.stableID) }
            return PracticePlan(id: UUID(), kind: .ensayoGeneral, items: items,
                                reason: "Ensayo general sin pistas anticipadas: mide si ya lo dominas solo.", suggestedDate: today)
        }
    }
}
