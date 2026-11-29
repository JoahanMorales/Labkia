import Foundation

/// Regla de silencio (IDEA §5.3 capa 1): pista si el silencio supera el umbral de su tipo de pausa.
/// - A media oración: el mayor de `midSentenceFloorSeconds` (0.9 s) y `medianPauseFactor` (2.5) × tu pausa mediana.
/// - En una pausa natural (coma, punto y coma, dos puntos): `naturalPauseThresholdSeconds` (1.4 s).
/// - Al final de una oración: `sentenceEndThresholdSeconds` (2.0 s).
/// El prior de la capa 2 baja el umbral en los puntos donde ya te trabaste (tope 40 %, piso 0.6 s).
public struct SilenceRule: DoubtRule {
    public init() {}

    /// El umbral en segundos para el tipo de pausa actual, antes del prior.
    public func baseThreshold(_ input: DoubtInput, config: DetectorConfig) -> Double {
        switch input.alignment.pauseContext {
        case .midSentence:
            let fromMedian = input.medianPause.map { $0 * config.medianPauseFactor } ?? 0
            return max(config.midSentenceFloorSeconds, fromMedian)
        case .naturalPause:
            return config.naturalPauseThresholdSeconds
        case .sentenceEnd:
            return config.sentenceEndThresholdSeconds
        }
    }

    public func evaluate(_ input: DoubtInput, config: DetectorConfig) -> DoubtDecision {
        let threshold = input.prior.adjustedThreshold(baseThreshold(input, config: config), config: config)
        let silence = input.silence.isSilent ? input.silence.silenceDuration : 0
        let shouldCue = input.silence.isSilent && silence >= threshold - 1e-9
        let anticipated = shouldCue && !input.prior.isNeutral
        return DoubtDecision(t: input.now, shouldCue: shouldCue, level: shouldCue ? input.prior.startLevel : nil,
                             trigger: shouldCue ? .silencio : nil,
                             reason: Self.reason(silence: silence, context: input.alignment.pauseContext,
                                                 cue: shouldCue, anticipated: anticipated),
                             measuredSilence: silence, threshold: threshold, anticipated: anticipated)
    }

    /// Una frase legible para el registro y el resumen ("1.3 s callado a media oración").
    static func reason(silence: Double, context: PauseContext, cue: Bool, anticipated: Bool) -> String {
        let seconds = String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), silence)
        var text: String
        switch context {
        case .midSentence: text = "\(seconds) s callado a media oración"
        case .naturalPause: text = "\(seconds) s callado en una pausa natural"
        case .sentenceEnd: text = "\(seconds) s de pausa al final de una oración"
        }
        if !cue { text += ": aún no" }
        if anticipated { text += " (pista anticipada: aquí ya te trabaste)" }
        return text
    }
}
