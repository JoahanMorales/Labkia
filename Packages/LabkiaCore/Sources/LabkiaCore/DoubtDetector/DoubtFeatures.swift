import Foundation

/// Las señales de la capa 3 (IDEA §5.3), calculadas en un solo lugar: las usa el detector en el teléfono y la
/// exportación de señales para entrenar (LBK-036), así entrenamiento y teléfono nunca difieren.
public enum DoubtFeatures {
    /// Nombres fijos de las señales (los pesos de `weights.json` usan estos nombres; "sesgo" es el término libre).
    public static let names = ["silencio_relativo", "pausa_media_oracion", "pausa_natural", "pausa_fin_oracion",
                               "posicion_en_oracion", "inicio_de_seccion", "segundos_sin_avanzar", "muletillas",
                               "prior", "segundos_desde_ultima_pista"]

    /// Contexto que el detector no tiene en `DoubtInput`.
    public struct Context: Sendable, Equatable {
        public var wordsInSegment: Int
        public var isSectionStart: Bool
        public var secondsSinceLastCue: Double?

        public init(wordsInSegment: Int, isSectionStart: Bool, secondsSinceLastCue: Double? = nil) {
            self.wordsInSegment = wordsInSegment
            self.isSectionStart = isSectionStart
            self.secondsSinceLastCue = secondsSinceLastCue
        }
    }

    public static func compute(_ input: DoubtInput, context: Context) -> [String: Double] {
        let median = input.medianPause ?? 0.4
        let silence = input.silence.isSilent ? input.silence.silenceDuration : 0
        let context3 = input.alignment.pauseContext
        return [
            "silencio_relativo": median > 0 ? silence / median : 0,
            "pausa_media_oracion": context3 == .midSentence ? 1 : 0,
            "pausa_natural": context3 == .naturalPause ? 1 : 0,
            "pausa_fin_oracion": context3 == .sentenceEnd ? 1 : 0,
            "posicion_en_oracion": context.wordsInSegment > 0
                ? min(1, Double(input.alignment.wordIndex) / Double(context.wordsInSegment)) : 0,
            "inicio_de_seccion": context.isSectionStart && input.alignment.wordIndex == 0 ? 1 : 0,
            "segundos_sin_avanzar": input.alignment.secondsWithoutAdvance,
            "muletillas": Double(input.alignment.fillersSinceAdvance),
            "prior": input.prior.isNeutral ? 0 : 1 - input.prior.thresholdFactor,
            "segundos_desde_ultima_pista": min(60, context.secondsSinceLastCue ?? 60),
        ]
    }
}
