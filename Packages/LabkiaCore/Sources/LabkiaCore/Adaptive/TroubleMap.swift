import Foundation

/// Da el prior de una posición del guion: (id estable de la oración, palabra).
public typealias PriorProvider = @Sendable (_ segmentStableID: String, _ wordIndex: Int) -> PositionPrior

/// Capa 2, te conoce (IDEA §5.3): dónde se traba el usuario, con olvido gradual. Es una caché derivada de las
/// sesiones (`docs/data/DATA.md` §1.3): se puede reconstruir sumando el historial en orden.
///
/// - Por guion, oración estable y palabra: trabas con olvido. Cada sesión que ensayó esa oración multiplica el conteo
///   por `priorDecay` (0.5) y suma 1 por cada traba ahí; una traba que el usuario marcó "sobraba" resta 1.
/// - Prior: con conteo ≥ 1 el umbral baja 20 %; con ≥ 1.5 (trabado ahí dos sesiones seguidas), 40 % (el tope).
///   Con el olvido a la mitad el conteo tiende a 2 sin alcanzarlo, por eso el tope se activa en 1.5. Si en las últimas 3 trabas ahí la corta
///   nunca bastó (al menos 2 trabas, todas media o larga), empieza en media.
/// - Las demostraciones no cuentan; una práctica solo hace olvidar las oraciones que ensayó (`covered`).
public struct TroubleMap: Sendable {
    struct Key: Hashable, Sendable {
        let scriptID: UUID
        let segmentStableID: String
        let wordIndex: Int
    }

    struct Entry: Sendable {
        var spot: TroubleSpot
        var recentLevels: [CueLevel]
    }

    /// Trabas recientes que se miran para decidir si la corta basta.
    static let recentWindow = 3
    /// Conteo desde el que el prior baja el umbral al tope.
    static let fullStrengthCount = 1.5

    private let config: DetectorConfig
    private var entries: [Key: Entry] = [:]

    public init(config: DetectorConfig = .v0) {
        self.config = config
    }

    /// Suma una sesión. `covered` son las oraciones (ids estables) que la sesión ensayó; solo esas olvidan.
    public mutating func update(session: Session, cues: [CueEvent], scriptID: UUID, covered: Set<String>,
                                labels: [Record] = []) {
        guard session.mode != .demostracion else { return }
        for key in entries.keys where key.scriptID == scriptID && covered.contains(key.segmentStableID) {
            entries[key]?.spot.decayedCount *= config.priorDecay
        }
        for cue in cues {
            let key = Key(scriptID: scriptID, segmentStableID: cue.segmentStableID, wordIndex: cue.wordIndex)
            let userSaidUnneeded = labels.last { record in
                if case .cueLabel(let label) = record { label.cueEventID == cue.id && label.source == .usuario } else { false }
            }.map { if case .cueLabel(let label) = $0 { label.label == .sobraba } else { false } } ?? false

            var entry = entries[key] ?? Entry(spot: TroubleSpot(scriptID: scriptID, segmentStableID: cue.segmentStableID,
                                                                wordIndex: cue.wordIndex, decayedCount: 0,
                                                                typicalLevel: cue.maxLevel, lastSeen: session.startedAt),
                                              recentLevels: [])
            if userSaidUnneeded {
                entry.spot.decayedCount = max(0, entry.spot.decayedCount - 1)
            } else {
                entry.spot.decayedCount += 1
                entry.recentLevels = Array((entry.recentLevels + [cue.maxLevel]).suffix(Self.recentWindow))
                entry.spot.typicalLevel = entry.recentLevels.min() ?? cue.maxLevel
                if cue.resumed, let seconds = cue.secondsToResume {
                    entry.spot.typicalSecondsToResume = entry.spot.typicalSecondsToResume.map { ($0 + seconds) / 2 } ?? seconds
                }
            }
            entry.spot.lastSeen = max(entry.spot.lastSeen, session.startedAt)
            entries[key] = entry
        }
    }

    public func prior(scriptID: UUID, segmentStableID: String, wordIndex: Int) -> PositionPrior {
        guard let entry = entries[Key(scriptID: scriptID, segmentStableID: segmentStableID, wordIndex: wordIndex)],
              entry.spot.decayedCount >= 1 - 1e-9 else { return .neutral }
        let strength = entry.spot.decayedCount >= Self.fullStrengthCount - 1e-9 ? 1.0 : 0.5
        let factor = 1 - config.priorMaxReduction * strength
        let shortNeverSuffices = entry.recentLevels.count >= 2 && !entry.recentLevels.contains(.corta)
        return PositionPrior(thresholdFactor: factor, startLevel: shortNeverSuffices ? .media : .corta)
    }

    /// Los puntos de un guion, del más grave al menos grave.
    public func spots(scriptID: UUID) -> [TroubleSpot] {
        entries.values.map(\.spot).filter { $0.scriptID == scriptID }
            .sorted { ($0.decayedCount, $0.segmentStableID, -$0.wordIndex) > ($1.decayedCount, $1.segmentStableID, -$1.wordIndex) }
    }

    /// Una función que el motor consulta en cada posición (`RehearsalEngine`, LBK-010).
    public func provider(scriptID: UUID) -> PriorProvider {
        let snapshot = self
        return { segmentStableID, wordIndex in
            snapshot.prior(scriptID: scriptID, segmentStableID: segmentStableID, wordIndex: wordIndex)
        }
    }
}
