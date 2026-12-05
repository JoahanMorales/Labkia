import Foundation

/// Qué tan probable es que el usuario se trabe en la posición actual, de 0 a 1 (LBK-065). Junta tres señales con
/// pesos fijos de `DetectorConfig` (sin entrenar): dónde se ha trabado antes, qué tan difícil es la palabra que sigue
/// y si su ritmo se viene frenando. Con riesgo alto, la regla de silencio espera menos a media oración.
public struct RiskScore: Codable, Sendable, Equatable {
    /// El prior de posición (capa 2): 0 sin historial, 1 con la reducción máxima.
    public var prior: Double
    /// La dificultad del texto que sigue.
    public var text: Double
    /// La desaceleración del ritmo.
    public var rhythm: Double
    /// La suma con pesos, acotada a 0…1.
    public var total: Double

    public init(prior: Double = 0, text: Double = 0, rhythm: Double = 0, total: Double = 0) {
        self.prior = prior
        self.text = text
        self.rhythm = rhythm
        self.total = total
    }

    public static let none = RiskScore()

    /// La dificultad de la palabra que sigue, tal como está escrita en el guion (con mayúsculas y signos).
    public static func text(of token: String, isSentenceStart: Bool) -> Double { 0 }

    /// Cuánto se frenó el ritmo: el último hueco entre palabras contra la mediana de la sesión.
    public static func rhythm(lastGap: Double?, medianGap: Double?) -> Double { 0 }

    /// Junta las tres señales con los pesos de `config`.
    public static func combine(prior: PositionPrior, text: Double, rhythm: Double, config: DetectorConfig) -> RiskScore {
        .none
    }
}
