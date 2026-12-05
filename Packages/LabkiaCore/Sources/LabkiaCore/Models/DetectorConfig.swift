import Foundation

/// Todos los números del detector, la escalera, la capa 2 y el diario, en un solo lugar (IDEA §5).
/// Son puntos de partida **[Por validar]**: ningún cambio entra sin correr `labkia-eval`. Cada sesión
/// guarda una copia completa en su `SessionContext`, así siempre se sabe con qué números se decidió.
public struct DetectorConfig: Codable, Sendable, Equatable {
    public var version = "v0"

    // Audio y pausas (IDEA §5.1)
    public var frameSeconds = 0.02
    public var calibrationSeconds = 2.0
    /// Silencio = RMS por debajo de `ruido × silenceFactor`.
    public var silenceFactor = 2.5
    /// Un silencio cuenta como pausa (para la mediana) desde esta duración; los huecos entre palabras no.
    public var minPauseSeconds = 0.15

    // Capa 1, regla de silencio (IDEA §5.3)
    public var midSentenceFloorSeconds = 0.9
    public var medianPauseFactor = 2.5
    public var naturalPauseThresholdSeconds = 1.4
    public var sentenceEndThresholdSeconds = 2.0

    // Capa 1, regla de atasco
    public var stallSeconds = 3.0

    // Escalera (IDEA §5.2)
    public var escalationDelaySeconds = 1.5
    public var shortCueWords = 2
    public var shortCueWordsAtSentenceStart = 3
    public var mediumCueWords = 5
    /// Tope de pistas por traba, contando la primera y cada escalón (3 = la escalera completa, como hoy).
    public var maxCuesPerEpisode = 3
    /// Tras una pista, no hay otra (traba nueva) en la misma oración hasta que el puntero pase a otra oración o
    /// pasen estos segundos desde la última pista. 0 = sin enfriamiento (como hoy).
    public var cueCooldownSeconds = 0.0
    /// Si el usuario vuelve a hablar (palabras que no son el eco de la pista, o voz sostenida pasado
    /// `echoTailSeconds` tras el fin estimado de la pista), la pista en curso se cancela y no sube de escalón.
    /// `false` = solo un avance del puntero la cancela (como hoy).
    public var cancelOnResumedVoice = false
    /// La espera para subir de escalón (`escalationDelaySeconds`) cuenta desde el fin de la pista (duración que
    /// informa `CueSpeaking.duration(of:)` o, si no, 0.4 s por palabra), no desde su inicio. `false` = desde el
    /// inicio (como hoy).
    public var escalateFromCueEnd = false
    /// Mientras suena la pista (dentro de la ventana de eco), voz sostenida con RMS de al menos este factor × el
    /// nivel de voz habitual del usuario la cancela: el usuario habla encima, no es el eco. 0 = apagado (como hoy).
    public var bargeInLevelFactor = 0.0
    /// Aviso visual sin sonido (`EngineOutput.preview`) al llegar el silencio a esta fracción del umbral.
    /// 0 = sin aviso (como hoy).
    public var previewFraction = 0.0

    // Capa 2 (IDEA §5.3)
    public var priorMaxReduction = 0.4
    public var priorFloorSeconds = 0.6
    public var priorDecay = 0.5

    // Riesgo continuo (LBK-065): el umbral a media oración baja donde es probable la traba.
    /// Hasta dónde baja el umbral a media oración con riesgo 1. 0 = sin riesgo continuo (como hoy).
    public var riskFloorSeconds = 0.0
    public var riskPriorWeight = 0.5
    public var riskTextWeight = 0.5
    public var riskRhythmWeight = 0.4

    // Motor y etiquetas
    public var implicitUnneededSeconds = 0.3
    public var maxRecognitionWaitSeconds = 1.5
    public var echoTailSeconds = 0.2
    public var candidateMinSilenceSeconds = 0.5

    // Alineador (IDEA §5.1)
    public var alignerRecentWordsMin = 4
    public var alignerRecentWordsMax = 6
    public var alignerLookaheadWords = 30
    public var alignerMaxJumpSentences = 2

    // Diario (`docs/data/DATA.md` §1.4)
    public var journalChunkSeconds = 2.0

    public init() {}

    /// Los valores de partida de IDEA §5.
    public static let v0 = DetectorConfig()

    /// LBK-062, tras el feedback en iPhone ("se adelanta", "me interrumpe"): más paciente a media oración, se calla
    /// si vuelves a hablar, como mucho 2 pistas por traba y sin trabas nuevas seguidas en la misma oración.
    /// Valores elegidos corriendo `labkia-eval --config v1` (tabla en `Fixtures/eval/README.md`). Solo la app
    /// (`RehearsalModel`) lo usa; el motor, las pruebas, el modo demostración y las sesiones guardadas siguen con `v0`.
    public static let v1: DetectorConfig = {
        var config = DetectorConfig()
        config.version = "v1"
        config.midSentenceFloorSeconds = 1.2
        config.medianPauseFactor = 3.0
        config.cancelOnResumedVoice = true
        config.maxCuesPerEpisode = 2
        config.cueCooldownSeconds = 4.0
        return config
    }()

    /// Motor v2 (`docs/research/2026-12-04-motor-v2.md` §3), tras el feedback en iPhone ("la pista tarda", "se
    /// repite", "sigue sonando aunque ya hablo"): umbrales más cortos, la subida de escalón espera a que termine la
    /// pista, se calla si hablas encima y avisa en pantalla a la mitad del umbral. Lo usa la app (`RehearsalModel`).
    public static let v2: DetectorConfig = {
        var config = DetectorConfig()
        config.version = "v2"
        config.midSentenceFloorSeconds = 0.8
        config.medianPauseFactor = 2.5
        config.naturalPauseThresholdSeconds = 1.3
        config.sentenceEndThresholdSeconds = 1.8
        config.maxRecognitionWaitSeconds = 1.5
        config.stallSeconds = 2.0
        config.escalationDelaySeconds = 2.0
        config.escalateFromCueEnd = true
        config.cancelOnResumedVoice = true
        config.bargeInLevelFactor = 0.5
        config.previewFraction = 0.5
        config.maxCuesPerEpisode = 2
        config.cueCooldownSeconds = 4.0
        // LBK-065: con riesgo alto (palabra difícil, punto donde ya te trabaste, ritmo que se frena) sopla desde 0.5 s.
        config.riskFloorSeconds = 0.5
        return config
    }()
}

extension DetectorConfig {
    enum CodingKeys: String, CodingKey {
        case version, frameSeconds, calibrationSeconds, silenceFactor, minPauseSeconds
        case midSentenceFloorSeconds, medianPauseFactor, naturalPauseThresholdSeconds, sentenceEndThresholdSeconds
        case stallSeconds, escalationDelaySeconds, shortCueWords, shortCueWordsAtSentenceStart, mediumCueWords
        case maxCuesPerEpisode, cueCooldownSeconds, cancelOnResumedVoice
        case escalateFromCueEnd, bargeInLevelFactor, previewFraction
        case priorMaxReduction, priorFloorSeconds, priorDecay
        case riskFloorSeconds, riskPriorWeight, riskTextWeight, riskRhythmWeight
        case implicitUnneededSeconds, maxRecognitionWaitSeconds, echoTailSeconds, candidateMinSilenceSeconds
        case alignerRecentWordsMin, alignerRecentWordsMax, alignerLookaheadWords, alignerMaxJumpSentences
        case journalChunkSeconds
    }

    /// Tolerante a versiones: un campo que falta (configuración guardada antes de que existiera) toma su
    /// valor por defecto, así una sesión vieja nunca deja de leerse (`docs/data/DATA.md` §1.7).
    public init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, _ value: inout T) throws {
            if let decoded = try c.decodeIfPresent(T.self, forKey: key) { value = decoded }
        }
        try read(.version, &version)
        try read(.frameSeconds, &frameSeconds)
        try read(.calibrationSeconds, &calibrationSeconds)
        try read(.silenceFactor, &silenceFactor)
        try read(.minPauseSeconds, &minPauseSeconds)
        try read(.midSentenceFloorSeconds, &midSentenceFloorSeconds)
        try read(.medianPauseFactor, &medianPauseFactor)
        try read(.naturalPauseThresholdSeconds, &naturalPauseThresholdSeconds)
        try read(.sentenceEndThresholdSeconds, &sentenceEndThresholdSeconds)
        try read(.stallSeconds, &stallSeconds)
        try read(.escalationDelaySeconds, &escalationDelaySeconds)
        try read(.shortCueWords, &shortCueWords)
        try read(.shortCueWordsAtSentenceStart, &shortCueWordsAtSentenceStart)
        try read(.mediumCueWords, &mediumCueWords)
        try read(.maxCuesPerEpisode, &maxCuesPerEpisode)
        try read(.cueCooldownSeconds, &cueCooldownSeconds)
        try read(.cancelOnResumedVoice, &cancelOnResumedVoice)
        try read(.escalateFromCueEnd, &escalateFromCueEnd)
        try read(.bargeInLevelFactor, &bargeInLevelFactor)
        try read(.previewFraction, &previewFraction)
        try read(.priorMaxReduction, &priorMaxReduction)
        try read(.priorFloorSeconds, &priorFloorSeconds)
        try read(.priorDecay, &priorDecay)
        try read(.riskFloorSeconds, &riskFloorSeconds)
        try read(.riskPriorWeight, &riskPriorWeight)
        try read(.riskTextWeight, &riskTextWeight)
        try read(.riskRhythmWeight, &riskRhythmWeight)
        try read(.implicitUnneededSeconds, &implicitUnneededSeconds)
        try read(.maxRecognitionWaitSeconds, &maxRecognitionWaitSeconds)
        try read(.echoTailSeconds, &echoTailSeconds)
        try read(.candidateMinSilenceSeconds, &candidateMinSilenceSeconds)
        try read(.alignerRecentWordsMin, &alignerRecentWordsMin)
        try read(.alignerRecentWordsMax, &alignerRecentWordsMax)
        try read(.alignerLookaheadWords, &alignerLookaheadWords)
        try read(.alignerMaxJumpSentences, &alignerMaxJumpSentences)
        try read(.journalChunkSeconds, &journalChunkSeconds)
    }
}
