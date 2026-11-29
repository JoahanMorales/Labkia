import AVFoundation
import Foundation
import LabkiaCore

/// Parámetros de audio que decide el spike 1 (H1, IDEA §7). Mientras, valores razonables; cuando el spike responda,
/// se anota aquí el resultado (ruta que funciona, latencia, si la cancelación de eco evita oír la pista).
enum AudioTuning {
    /// Un nivel de audio por bloque (debe coincidir con `DetectorConfig.frameSeconds`).
    static let blockSeconds = 0.02
    /// Bluetooth: HFP permite el micrófono de los audífonos; A2DP da mejor salida con el micrófono del iPhone.
    static let options: AVAudioSession.CategoryOptions = [.allowBluetoothHFP, .allowBluetoothA2DP, .defaultToSpeaker]
    /// Procesamiento de voz del sistema: cancela el eco de la pista en el micrófono (IDEA §5.1).
    static let voiceProcessing = true
}

/// Lo que la pantalla necesita saber del audio (LBK-019): pausar el ensayo y avisar.
enum AudioEvent: Sendable, Equatable {
    case interrupted
    case resumed
    case routeChanged(String)
}

/// Micrófono → `AudioInput` (LBK-013). En el hilo de audio solo se acumulan sumas para el RMS y el pico de cada bloque
/// de 20 ms, sin reservar memoria ni bloquear; cada bloque sale como `AudioFrame` por un `AsyncStream` acotado.
/// Nada se escribe a disco. Comparte el `AVAudioEngine` con la voz de las pistas (LBK-015).
actor EngineAudioInput: AudioInput {
    private let engine: AVAudioEngine
    private var continuation: AsyncStream<AudioFrame>.Continuation?
    private var observers: [NSObjectProtocol] = []
    private let eventStream: AsyncStream<AudioEvent>
    private let eventContinuation: AsyncStream<AudioEvent>.Continuation
    private var forwarder: (@Sendable (AVAudioPCMBuffer) -> Void)?

    init(engine: AVAudioEngine) {
        self.engine = engine
        (eventStream, eventContinuation) = AsyncStream.makeStream(of: AudioEvent.self, bufferingPolicy: .bufferingNewest(16))
    }

    /// Interrupciones (llamadas) y cambios de ruta (desconectar audífonos).
    nonisolated var events: AsyncStream<AudioEvent> { eventStream }

    /// La ruta actual para el `SessionContext`: "integrado", "cable", "bluetooth" u "otro".
    nonisolated static var currentRoute: String {
        guard let output = AVAudioSession.sharedInstance().currentRoute.outputs.first else { return "ninguno" }
        switch output.portType {
        case .builtInSpeaker, .builtInReceiver: return "integrado"
        case .headphones, .usbAudio, .lineOut: return "cable"
        case .bluetoothA2DP, .bluetoothHFP, .bluetoothLE: return "bluetooth"
        default: return "otro"
        }
    }

    /// Reenvía cada búfer del micrófono (una copia) a otro consumidor, p. ej. el reconocedor de voz (LBK-014), porque
    /// el micrófono solo admite un tap. Se llama antes de `start()`.
    func setBufferForwarder(_ forwarder: (@Sendable (AVAudioPCMBuffer) -> Void)?) {
        self.forwarder = forwarder
    }

    func start() async throws -> AsyncStream<AudioFrame> {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: AudioTuning.options)
        try session.setActive(true)
        observeSession()

        if engine.isRunning { engine.stop() }
        let input = engine.inputNode
        if AudioTuning.voiceProcessing { try input.setVoiceProcessingEnabled(true) }
        let format = input.outputFormat(forBus: 0)
        let (stream, continuation) = AsyncStream.makeStream(of: AudioFrame.self, bufferingPolicy: .bufferingNewest(500))
        self.continuation = continuation
        let accumulator = FrameAccumulator(sampleRate: format.sampleRate, blockSeconds: AudioTuning.blockSeconds,
                                           continuation: continuation)
        let forward = forwarder
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: AVAudioFrameCount(format.sampleRate * AudioTuning.blockSeconds), format: format) { buffer, _ in
            accumulator.consume(buffer)
            // El tap reutiliza su búfer: se reenvía una copia (pequeña: un bloque de ~20 ms).
            if let forward, let copy = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: buffer.frameLength),
               let source = buffer.floatChannelData, let target = copy.floatChannelData {
                copy.frameLength = buffer.frameLength
                for channel in 0..<Int(buffer.format.channelCount) {
                    target[channel].update(from: source[channel], count: Int(buffer.frameLength))
                }
                forward(copy)
            }
        }
        engine.prepare()
        try engine.start()
        return stream
    }

    func stop() async {
        engine.inputNode.removeTap(onBus: 0)
        continuation?.finish()
        continuation = nil
        for observer in observers { NotificationCenter.default.removeObserver(observer) }
        observers = []
    }

    private func observeSession() {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default
        let events = eventContinuation
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: nil) { note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            events.yield(raw.flatMap(AVAudioSession.InterruptionType.init(rawValue:)) == .began ? .interrupted : .resumed)
        })
        observers.append(center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: nil) { _ in
            events.yield(.routeChanged(EngineAudioInput.currentRoute))
        })
    }
}

/// Acumula muestras en bloques de 20 ms dentro del hilo de audio. Solo lo toca el hilo del tap (un hilo a la vez),
/// por eso `@unchecked Sendable` sin candado: no reserva memoria ni bloquea en tiempo real.
private final class FrameAccumulator: @unchecked Sendable {
    private let samplesPerBlock: Int
    private let sampleRate: Double
    private let continuation: AsyncStream<AudioFrame>.Continuation
    private var sumSquares: Double = 0
    private var peak: Float = 0
    private var count = 0
    private var blockIndex = 0

    init(sampleRate: Double, blockSeconds: Double, continuation: AsyncStream<AudioFrame>.Continuation) {
        self.sampleRate = sampleRate
        samplesPerBlock = max(1, Int((sampleRate * blockSeconds).rounded()))
        self.continuation = continuation
    }

    func consume(_ buffer: AVAudioPCMBuffer) {
        guard let channel = buffer.floatChannelData?[0] else { return }
        for i in 0..<Int(buffer.frameLength) {
            let sample = channel[i]
            sumSquares += Double(sample * sample)
            peak = max(peak, abs(sample))
            count += 1
            if count == samplesPerBlock {
                let t = Double(blockIndex * samplesPerBlock) / sampleRate
                continuation.yield(AudioFrame(t: (t * 1000).rounded() / 1000, rms: (sumSquares / Double(count)).squareRoot(),
                                              peak: Double(peak)))
                blockIndex += 1
                sumSquares = 0
                peak = 0
                count = 0
            }
        }
    }
}
