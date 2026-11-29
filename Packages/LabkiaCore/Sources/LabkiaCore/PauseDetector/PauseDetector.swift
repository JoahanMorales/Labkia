import Foundation

/// Lo que sabe el detector de pausas tras cada bloque de audio.
public struct PauseState: Sendable, Equatable {
    public var isCalibrated = false
    public var noiseFloor: Double?
    public var isSilent = false
    /// Inicio (`t`) del silencio en curso.
    public var silenceStart: Double?
    /// Duración del silencio en curso hasta el final del bloque actual; 0 si hay voz.
    public var silenceDuration: Double = 0
    /// Mediana de las pausas completas de al menos `minPauseSeconds` (o la de sesiones anteriores).
    public var medianPause: Double?
    public var completedPauses = 0

    public init() {}
}

/// Mide el silencio en el audio, no en el texto, porque el reconocimiento llega tarde (IDEA §5.1).
///
/// - Calibra el ruido de fondo con el percentil 20 del RMS de los primeros `calibrationSeconds`: aguanta que el
///   usuario empiece a hablar antes de tiempo (hasta 80 % de voz en la ventana).
/// - Silencio = RMS por debajo de `ruido × silenceFactor`.
/// - El ruido se re-estima despacio solo con bloques cercanos al ruido actual (baja libre, sube poco), así la voz
///   suave nunca lo arrastra hacia arriba (revisión de LBK-006). Si el ruido sube de golpe (la calle), al principio
///   parece voz; cuando un nivel se mantiene estable (la voz fluctúa, el ruido no) durante `stationarySeconds`,
///   se toma como el nuevo ruido, con un tope de `maxNoiseRise` veces el ruido calibrado para que un "eeeeh"
///   sostenido nunca se confunda con ruido (de eso se encarga la regla de atasco).
/// - Una pausa cuenta para la mediana si dura al menos `minPauseSeconds` y hubo voz antes.
public struct PauseDetector: Sendable {
    /// Ajustes internos de la adaptación al ruido. Van con `LabkiaCore.engineVersion` (no en `DetectorConfig`)
    /// porque no son umbrales de decisión; si se vuelven ajustables, pasan a `DetectorConfig`.
    public struct Tuning: Sendable, Equatable {
        public var noiseAdaptAlpha = 0.02
        public var stationaryWindowFrames = 50
        public var stationaryMaxVariation = 0.15
        public var stationarySeconds = 3.0
        public var maxNoiseRise = 5.0
        /// Solo los bloques por debajo de `ruido × adaptCeiling` ajustan el ruido en los silencios.
        public var adaptCeiling = 1.2
        public var calibrationPercentile = 0.2
        public init() {}
    }

    private let config: DetectorConfig
    private let tuning: Tuning
    private let baselineMedian: Double?
    private var firstT: Double?
    private var calibrationLevels: [Double] = []
    private var calibratedNoise: Double?
    private var noise: Double?
    private var heardVoice = false
    private var pauses: [Double] = []
    private var recent: [(t: Double, rms: Double)] = []
    private var stationaryStart: Double?

    public private(set) var state = PauseState()

    public init(config: DetectorConfig = .v0, baseline: UserBaseline? = nil, tuning: Tuning = Tuning()) {
        self.config = config
        self.tuning = tuning
        baselineMedian = baseline?.medianPause
        state.medianPause = baselineMedian
    }

    @discardableResult
    public mutating func process(_ frame: AudioFrame) -> PauseState {
        let start = firstT ?? frame.t
        firstT = start
        let frameEnd = frame.t + config.frameSeconds

        guard let currentNoise = noise else {
            calibrationLevels.append(frame.rms)
            if frameEnd - start >= config.calibrationSeconds - 1e-9 {
                let floor = Self.percentile(calibrationLevels, tuning.calibrationPercentile) ?? frame.rms
                calibratedNoise = floor
                noise = floor
                state.isCalibrated = true
                state.noiseFloor = floor
            }
            return state
        }

        recent.append((frame.t, frame.rms))
        if recent.count > tuning.stationaryWindowFrames { recent.removeFirst(recent.count - tuning.stationaryWindowFrames) }

        var threshold = currentNoise * config.silenceFactor
        var silent = frame.rms < threshold
        if silent {
            stationaryStart = nil
        } else if let newNoise = stationaryNoise(threshold: threshold, frameEnd: frameEnd) {
            noise = newNoise
            threshold = newNoise * config.silenceFactor
            silent = frame.rms < threshold
        }

        if silent {
            if !state.isSilent {
                state.silenceStart = stationaryStart ?? frame.t
                stationaryStart = nil
            }
            state.isSilent = true
            state.silenceDuration = frameEnd - (state.silenceStart ?? frame.t)
            if let n = noise, frame.rms < n * tuning.adaptCeiling { noise = n + tuning.noiseAdaptAlpha * (frame.rms - n) }
        } else {
            if state.isSilent, heardVoice, let silenceStart = state.silenceStart {
                let pause = frame.t - silenceStart
                if pause >= config.minPauseSeconds - 1e-9 { pauses.append(pause) }
            }
            heardVoice = true
            state.isSilent = false
            state.silenceStart = nil
            state.silenceDuration = 0
        }
        state.noiseFloor = noise
        state.completedPauses = pauses.count
        state.medianPause = Self.median(pauses) ?? baselineMedian
        return state
    }

    /// El nuevo nivel de ruido si los últimos bloques son un nivel estable por encima del umbral, sostenido el
    /// tiempo suficiente y sin pasar del tope; si no, nil.
    private mutating func stationaryNoise(threshold: Double, frameEnd: Double) -> Double? {
        guard recent.count == tuning.stationaryWindowFrames, let calibrated = calibratedNoise else {
            stationaryStart = nil
            return nil
        }
        let levels = recent.map(\.rms)
        let mean = levels.reduce(0, +) / Double(levels.count)
        let variance = levels.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(levels.count)
        let steady = mean > 0 && variance.squareRoot() / mean < tuning.stationaryMaxVariation
        guard steady, levels.allSatisfy({ $0 >= threshold }), mean <= calibrated * tuning.maxNoiseRise else {
            stationaryStart = nil
            return nil
        }
        let since = stationaryStart ?? recent[0].t
        stationaryStart = since
        guard frameEnd - since >= tuning.stationarySeconds - 1e-9 else { return nil }
        return Self.median(levels)
    }

    static func percentile(_ values: [Double], _ p: Double) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        return sorted[min(sorted.count - 1, max(0, Int((Double(sorted.count - 1) * p).rounded())))]
    }

    static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let mid = sorted.count / 2
        return sorted.count % 2 == 1 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2
    }
}
