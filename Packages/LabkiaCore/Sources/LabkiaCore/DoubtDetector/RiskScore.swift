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

    /// La dificultad de la palabra que sigue, tal como está escrita en el guion (con mayúsculas y signos). Suma, con
    /// tope 1: palabra larga, número, sigla, nombre propio e inicio de oración. Son las posiciones donde la memoria
    /// falla más seguido; los pesos son puntos de partida **[Por validar]** con ensayos reales.
    public static func text(of token: String, isSentenceStart: Bool) -> Double {
        let letters = token.filter { $0.isLetter || $0.isNumber }
        guard !letters.isEmpty else { return 0 }
        var score = 0.0
        if letters.contains(where: \.isNumber) {
            score += numberWeight
        } else {
            let upper = letters.filter(\.isUppercase).count
            if letters.count >= 2, upper == letters.count {
                score += acronymWeight
            } else if !isSentenceStart, letters.first?.isUppercase == true {
                score += properNounWeight
            }
            if letters.count >= longWordLetters { score += longWordWeight }
        }
        if isSentenceStart { score += sentenceStartWeight }
        return min(1, score)
    }

    static let longWordLetters = 10
    static let longWordWeight = 0.5
    static let numberWeight = 0.7
    static let acronymWeight = 0.7
    static let properNounWeight = 0.6
    static let sentenceStartWeight = 0.3

    /// Cuánto se frenó el ritmo: el último hueco entre palabras contra la mediana de la sesión. Igual o más rápido
    /// es 0; el doble de lento (o más) es 1.
    public static func rhythm(lastGap: Double?, medianGap: Double?) -> Double {
        guard let lastGap, let medianGap, medianGap > 0 else { return 0 }
        return min(1, max(0, lastGap / medianGap - 1))
    }

    /// Junta las tres señales con los pesos de `config`. El prior de posición cuenta según cuánto baja el umbral:
    /// la reducción máxima (`priorMaxReduction`) es riesgo 1.
    public static func combine(prior: PositionPrior, text: Double, rhythm: Double, config: DetectorConfig) -> RiskScore {
        let reduction = max(0, 1 - prior.thresholdFactor)
        let priorRisk = config.priorMaxReduction > 0 ? min(1, reduction / config.priorMaxReduction) : 0
        let total = config.riskPriorWeight * priorRisk + config.riskTextWeight * text + config.riskRhythmWeight * rhythm
        return RiskScore(prior: priorRisk, text: text, rhythm: rhythm, total: min(1, max(0, total)))
    }

    /// Para la razón de la decisión: "riesgo 0.62 (prior 0.50, texto 0.70, ritmo 0.00)".
    var summary: String {
        func f(_ value: Double) -> String { String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), value) }
        return "riesgo \(f(total)) (prior \(f(prior)), texto \(f(text)), ritmo \(f(rhythm)))"
    }
}
