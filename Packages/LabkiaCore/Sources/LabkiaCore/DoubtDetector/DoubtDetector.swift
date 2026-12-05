import Foundation

/// Lo que mira una regla de duda en un instante.
public struct DoubtInput: Sendable {
    public var now: Double
    public var silence: PauseState
    public var alignment: AlignmentState
    public var baseline: UserBaseline?
    public var prior: PositionPrior
    /// Si hay reconocimiento de voz (sin él, solo cuenta el silencio).
    public var recognitionAvailable: Bool
    /// El riesgo de traba en esta posición (LBK-065); nil = no se calcula (como antes).
    public var risk: RiskScore?

    public init(now: Double, silence: PauseState, alignment: AlignmentState, baseline: UserBaseline? = nil,
                prior: PositionPrior = .neutral, recognitionAvailable: Bool = true, risk: RiskScore? = nil) {
        self.risk = risk
        self.now = now
        self.silence = silence
        self.alignment = alignment
        self.baseline = baseline
        self.prior = prior
        self.recognitionAvailable = recognitionAvailable
    }

    /// La pausa mediana del usuario: la de esta sesión o, si aún no hay, la de sesiones anteriores.
    public var medianPause: Double? { silence.medianPause ?? baseline?.medianPause }
}

/// Una regla de la capa 1 (IDEA §5.3). Devuelve la decisión que tomaría: con pista o sin pista.
public protocol DoubtRule: Sendable {
    func evaluate(_ input: DoubtInput, config: DetectorConfig) -> DoubtDecision
}

/// Decide cuándo dar pista (paso 3, IDEA §5.3). Determinista: la misma entrada da la misma decisión.
/// Combina reglas: dispara la primera que dé pista; si ninguna, devuelve la decisión sin pista de la primera
/// (con su umbral y silencio medido, para registrar el momento candidato, `docs/data/DATA.md`).
public struct DoubtDetector: Sendable {
    public let config: DetectorConfig
    public let rules: [any DoubtRule]

    public init(config: DetectorConfig = .v0, rules: [any DoubtRule] = [SilenceRule()]) {
        self.config = config
        self.rules = rules
    }

    public func decide(silence: PauseState, alignment: AlignmentState, baseline: UserBaseline? = nil,
                       prior: PositionPrior = .neutral, now: Double, recognitionAvailable: Bool = true,
                       risk: RiskScore? = nil) -> DoubtDecision {
        decide(DoubtInput(now: now, silence: silence, alignment: alignment, baseline: baseline, prior: prior,
                          recognitionAvailable: recognitionAvailable, risk: risk))
    }

    public func decide(_ input: DoubtInput) -> DoubtDecision {
        let decisions = rules.map { $0.evaluate(input, config: config) }
        if let cue = decisions.first(where: \.shouldCue) { return cue }
        return decisions.first ?? DoubtDecision(t: input.now, shouldCue: false, reason: "sin reglas",
                                                measuredSilence: input.silence.silenceDuration, threshold: .infinity)
    }
}
