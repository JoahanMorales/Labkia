import AVFoundation
import Foundation
import Speech

/// Graba una toma (una oración leída por el usuario) para «Grabar con mi voz» (LBK-066) y saca de ella en qué segundo
/// empieza cada palabra con el reconocedor del teléfono. El audio nunca sale del dispositivo.
final class VoiceTakeRecorder: @unchecked Sendable {
    enum Failure: Error { case noInput, emptyTake, recognitionUnavailable, recognitionTimedOut }

    /// Lo más que se espera al reconocedor por una oración.
    static let transcribeTimeoutSeconds = 12.0

    private let engine = AVAudioEngine()
    private let lock = NSLock()
    private var file: AVAudioFile?
    private var running = false

    /// Empieza a grabar en `url`. `onLevel` recibe el nivel (RMS) y la duración de cada bloque, desde el hilo de audio.
    func start(to url: URL, onLevel: @escaping @Sendable (Double, Double) -> Void) throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP])
        try session.setActive(true)
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw Failure.noInput }
        try? FileManager.default.removeItem(at: url)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let file = try AVAudioFile(forWriting: url, settings: format.settings, commonFormat: format.commonFormat,
                                   interleaved: format.isInterleaved)
        lock.withLock { self.file = file }
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let self, let data = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
            self.lock.withLock { try? self.file?.write(from: buffer) }
            var sum: Float = 0
            for i in 0..<Int(buffer.frameLength) { sum += data[i] * data[i] }
            onLevel(Double((sum / Float(buffer.frameLength)).squareRoot()), Double(buffer.frameLength) / format.sampleRate)
        }
        engine.prepare()
        try engine.start()
        running = true
    }

    /// Deja de grabar y cierra el archivo.
    func stop() {
        guard running else { return }
        running = false
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        lock.withLock { file = nil }
    }

    /// Recorta el silencio de los extremos y sube el volumen de la toma a un nivel parejo. Devuelve su duración.
    static func polish(_ source: URL, into target: URL) throws -> Double {
        let input = try AVAudioFile(forReading: source)
        let format = input.processingFormat
        guard input.length > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(input.length)) else {
            throw Failure.emptyTake
        }
        try input.read(into: buffer)
        guard let channel = buffer.floatChannelData?[0] else { throw Failure.emptyTake }
        let count = Int(buffer.frameLength)
        var peak: Float = 0
        for i in 0..<count { peak = max(peak, abs(channel[i])) }
        guard peak > 0.001 else { throw Failure.emptyTake }
        // Voz = por encima del 8 % del pico; se deja un margen antes y después.
        let gate = peak * 0.08
        let first = (0..<count).first { abs(channel[$0]) > gate } ?? 0
        let last = (0..<count).last { abs(channel[$0]) > gate } ?? count - 1
        let start = max(0, first - Int(format.sampleRate * leadSeconds))
        let end = min(count, last + Int(format.sampleRate * tailSeconds))
        guard end > start, let mono = AVAudioFormat(standardFormatWithSampleRate: format.sampleRate, channels: 1),
              let out = AVAudioPCMBuffer(pcmFormat: mono, frameCapacity: AVAudioFrameCount(end - start)),
              let output = out.floatChannelData?[0] else { throw Failure.emptyTake }
        out.frameLength = AVAudioFrameCount(end - start)
        let gain = min(targetPeak / peak, maxGain)
        for i in 0..<(end - start) { output[i] = channel[start + i] * gain }
        try? FileManager.default.removeItem(at: target)
        let file = try AVAudioFile(forWriting: target, settings: mono.settings, commonFormat: mono.commonFormat,
                                   interleaved: mono.isInterleaved)
        try file.write(from: out)
        return Double(end - start) / format.sampleRate
    }

    static let leadSeconds = 0.12
    static let tailSeconds = 0.25
    static let targetPeak: Float = 0.8
    static let maxGain: Float = 8

    /// Lo que oyó el reconocedor del teléfono en la toma, con el inicio de cada palabra. Solo en el dispositivo.
    static func transcribe(_ url: URL, locale: Locale = Locale(identifier: "es-MX")) async throws -> [VoiceTimings.Heard] {
        guard SFSpeechRecognizer.authorizationStatus() == .authorized,
              let recognizer = SFSpeechRecognizer(locale: locale), recognizer.isAvailable,
              recognizer.supportsOnDeviceRecognition else { throw Failure.recognitionUnavailable }
        let request = SFSpeechURLRecognitionRequest(url: url)
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = false
        request.addsPunctuation = false
        return try await withCheckedThrowingContinuation { continuation in
            let once = Once()
            // Si el reconocedor no entrega ni resultado ni error, la toma se da por perdida (se pide repetir) en vez
            // de dejar la pantalla esperando.
            let timeout = Task {
                try? await Task.sleep(for: .seconds(transcribeTimeoutSeconds))
                if !Task.isCancelled, once.claim() { continuation.resume(throwing: Failure.recognitionTimedOut) }
            }
            let task = recognizer.recognitionTask(with: request) { result, error in
                defer { if result?.isFinal == true || error != nil { timeout.cancel() } }
                if let result, result.isFinal {
                    let heard = result.bestTranscription.segments.map {
                        VoiceTimings.Heard(text: $0.substring, start: $0.timestamp)
                    }
                    if once.claim() { continuation.resume(returning: heard) }
                } else if let error {
                    if once.claim() { continuation.resume(throwing: error) }
                }
            }
            _ = task
        }
    }
}

/// Para reanudar una continuación una sola vez desde un callback que puede llamarse varias.
private final class Once: @unchecked Sendable {
    private let lock = NSLock()
    private var used = false
    func claim() -> Bool { lock.withLock { if used { return false }; used = true; return true } }
}
