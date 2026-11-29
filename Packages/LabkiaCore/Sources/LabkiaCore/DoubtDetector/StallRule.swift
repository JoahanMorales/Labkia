import Foundation

/// Regla de atasco (IDEA §5.3 capa 1): te trabas diciendo "eeeh… este…" sin quedarte callado.
///
/// Pista si el puntero no avanza en `stallSeconds` (3 s) mientras hay voz y lo dicho desde el último avance son al
/// menos `minimumFillers` muletillas o repeticiones. Palabras nuevas con sentido (improvisar) no cuentan, ni voz sin
/// palabras reconocidas. Sin reconocimiento no hay forma de saberlo: la regla no dispara. Si el usuario está callado,
/// decide la regla de silencio. El prior de la capa 2 acorta el plazo con el mismo tope (40 %).
public struct StallRule: DoubtRule {
    /// Muletillas o repeticiones necesarias: una sola suelta no es una traba.
    public static let minimumFillers = 2

    public init() {}

    public func evaluate(_ input: DoubtInput, config: DetectorConfig) -> DoubtDecision {
        let stalled = input.alignment.secondsWithoutAdvance
        let factor = input.prior.isNeutral ? 1 : max(input.prior.thresholdFactor, 1 - config.priorMaxReduction)
        let threshold = config.stallSeconds * factor
        let shouldCue = input.recognitionAvailable && !input.silence.isSilent
            && input.alignment.fillersSinceAdvance >= Self.minimumFillers
            && stalled >= threshold - 1e-9
        let anticipated = shouldCue && !input.prior.isNeutral
        let seconds = String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), stalled)
        var reason = shouldCue ? "\(seconds) s atorado entre muletillas sin avanzar" : "\(seconds) s sin avanzar: no es atasco"
        if anticipated { reason += " (pista anticipada: aquí ya te trabaste)" }
        return DoubtDecision(t: input.now, shouldCue: shouldCue, level: shouldCue ? input.prior.startLevel : nil,
                             trigger: shouldCue ? .atasco : nil, reason: reason, measuredSilence: 0,
                             threshold: threshold, anticipated: anticipated)
    }
}
