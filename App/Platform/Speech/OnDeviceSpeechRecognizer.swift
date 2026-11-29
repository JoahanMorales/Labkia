import AVFoundation
import Foundation
import LabkiaCore
import Speech

/// Voz a texto en el iPhone, en es-MX y sin red (LBK-014, IDEA §5.1, §7 spike 2).
/// - Prefiere `SpeechTranscriber` (iOS 26) con resultados progresivos y tiempo por palabra; si el dispositivo o el
///   idioma no lo soportan, usa `SFSpeechRecognizer` exigiendo reconocimiento en el dispositivo.
/// - Cada palabra sale como `RecognizedWord` con `spokenAt` (tiempo del audio, misma escala que `AudioFrame.t`) y
///   `receivedAt` (cuándo llegó). Las provisionales se reemplazan por las finales (mismo `spokenAt`), nunca se duplican.
/// - Recibe el audio por `feed` (lo reenvía `EngineAudioInput`, que es dueño del único tap del micrófono).
/// - Si se detiene en una sesión larga, el motor sigue con silencio solamente; la pantalla lo avisa (LBK-019).
/// Qué API queda la decide el spike 2 (Cristopher); se anota aquí el resultado.
/// Clase con candado (no actor) porque envuelve objetos de AVFoundation/Speech que no son `Sendable`;
/// todo el estado mutable está protegido por `lock`.
final class OnDeviceSpeechRecognizer: SpeechRecognizing, @unchecked Sendable {
    static let locale = Locale(identifier: "es-MX")

    private let lock = NSLock()
    private let input: AsyncStream<OwnedBuffer>
    private let inputContinuation: AsyncStream<OwnedBuffer>.Continuation
    private var tasks: [Task<Void, Never>] = []
    private var startedAt = ContinuousClock.now
    private var sfRequest: SFSpeechAudioBufferRecognitionRequest?
    private var sfTask: SFSpeechRecognitionTask?
    private var analyzer: SpeechAnalyzer?
    /// "SpeechTranscriber" o "SFSpeechRecognizer", para el `SessionContext`.
    private var currentAPI = "ninguna"
    var api: String { lock.withLock { currentAPI } }

    init() {
        (input, inputContinuation) = AsyncStream.makeStream(of: OwnedBuffer.self, bufferingPolicy: .bufferingNewest(250))
    }

    /// Recibe un búfer del micrófono (desde el hilo de audio): solo lo encola.
    func feed(_ buffer: AVAudioPCMBuffer) {
        inputContinuation.yield(OwnedBuffer(buffer: buffer))
    }

    func isAvailable() async -> Bool {
        guard SFSpeechRecognizer.authorizationStatus() == .authorized else { return false }
        if SpeechTranscriber.isAvailable, await SpeechTranscriber.supportedLocale(equivalentTo: Self.locale) != nil {
            return true
        }
        return SFSpeechRecognizer(locale: Self.locale)?.supportsOnDeviceRecognition == true
    }

    func start() async throws -> AsyncStream<RecognizedWord> {
        lock.withLock { startedAt = .now }
        let (words, output) = AsyncStream.makeStream(of: RecognizedWord.self, bufferingPolicy: .bufferingNewest(500))
        if SpeechTranscriber.isAvailable, let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Self.locale) {
            try await startTranscriber(locale: locale, output: output)
            lock.withLock { currentAPI = "SpeechTranscriber" }
        } else if let recognizer = SFSpeechRecognizer(locale: Self.locale), recognizer.supportsOnDeviceRecognition {
            startLegacy(recognizer, output: output)
            lock.withLock { currentAPI = "SFSpeechRecognizer" }
        } else {
            output.finish()
            lock.withLock { currentAPI = "ninguna" }
        }
        return words
    }

    func stop() async {
        let (running, request, task, analyzer) = lock.withLock { () -> ([Task<Void, Never>], SFSpeechAudioBufferRecognitionRequest?, SFSpeechRecognitionTask?, SpeechAnalyzer?) in
            defer { tasks = []; sfRequest = nil; sfTask = nil; self.analyzer = nil }
            return (tasks, sfRequest, sfTask, self.analyzer)
        }
        for t in running { t.cancel() }
        request?.endAudio()
        task?.cancel()
        try? await analyzer?.finalizeAndFinishThroughEndOfInput()
    }

    // MARK: SpeechTranscriber (iOS 26)

    private func startTranscriber(locale: Locale, output: AsyncStream<RecognizedWord>.Continuation) async throws {
        let transcriber = SpeechTranscriber(locale: locale, preset: .timeIndexedProgressiveTranscription)
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            try await request.downloadAndInstall()
        }
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        lock.withLock { self.analyzer = analyzer }
        let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber])
        let (analyzerInput, builder) = AsyncStream.makeStream(of: AnalyzerInput.self)
        let source = input
        let feeder = Task.detached {
            var converter: AVAudioConverter?
            for await owned in source {
                let buffer = owned.buffer
                guard let format else { builder.yield(AnalyzerInput(buffer: buffer)); continue }
                if buffer.format == format { builder.yield(AnalyzerInput(buffer: buffer)); continue }
                if converter == nil || converter?.inputFormat != buffer.format {
                    converter = AVAudioConverter(from: buffer.format, to: format)
                }
                if let converter, let converted = Self.convert(buffer, with: converter, to: format) {
                    builder.yield(AnalyzerInput(buffer: converted))
                }
            }
            builder.finish()
        }
        try await analyzer.start(inputSequence: analyzerInput)
        let started = lock.withLock { startedAt }
        let results = OwnedTranscriber(transcriber: transcriber)
        let reader = Task.detached {
            do {
                for try await result in results.transcriber.results {
                    let received = Self.seconds(since: started)
                    for run in result.text.runs {
                        guard let range = run.audioTimeRange else { continue }
                        let text = String(result.text[run.range].characters).trimmingCharacters(in: .whitespaces)
                        guard !text.isEmpty else { continue }
                        output.yield(RecognizedWord(text: text, isFinal: result.isFinal,
                                                    spokenAt: range.start.seconds, receivedAt: received))
                    }
                }
            } catch {}
            output.finish()
        }
        lock.withLock { tasks += [feeder, reader] }
    }

    // MARK: SFSpeechRecognizer en el dispositivo (respaldo)

    private func startLegacy(_ recognizer: SFSpeechRecognizer, output: AsyncStream<RecognizedWord>.Continuation) {
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        request.addsPunctuation = false
        let owned = OwnedRequest(request: request)
        let source = input
        let feeder = Task.detached {
            for await buffer in source { owned.request.append(buffer.buffer) }
            owned.request.endAudio()
        }
        let started = lock.withLock { startedAt }
        let task = recognizer.recognitionTask(with: request) { result, error in
            if let result {
                let received = Self.seconds(since: started)
                for segment in result.bestTranscription.segments {
                    output.yield(RecognizedWord(text: segment.substring, isFinal: result.isFinal,
                                                spokenAt: segment.timestamp, receivedAt: received))
                }
            }
            if error != nil || result?.isFinal == true { output.finish() }
        }
        lock.withLock { sfRequest = request; sfTask = task; tasks.append(feeder) }
    }

    // MARK: Utilidades

    static func seconds(since start: ContinuousClock.Instant) -> Double {
        let elapsed = ContinuousClock.now - start
        return Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
    }

    static func convert(_ buffer: AVAudioPCMBuffer, with converter: AVAudioConverter,
                                    to format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let ratio = format.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 32
        guard let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return nil }
        nonisolated(unsafe) var consumed = false
        var error: NSError?
        converter.convert(to: out, error: &error) { _, status in
            if consumed { status.pointee = .noDataNow; return nil }
            consumed = true
            status.pointee = .haveData
            return buffer
        }
        return error == nil && out.frameLength > 0 ? out : nil
    }
}

/// Un búfer cuyo dueño es quien lo recibe: el productor entrega una copia y no la vuelve a tocar.
private struct OwnedBuffer: @unchecked Sendable { let buffer: AVAudioPCMBuffer }
/// El transcriptor se lee solo desde la tarea de resultados.
private struct OwnedTranscriber: @unchecked Sendable { let transcriber: SpeechTranscriber }
/// La petición de SFSpeech se alimenta solo desde la tarea que recibe el audio.
private struct OwnedRequest: @unchecked Sendable { let request: SFSpeechAudioBufferRecognitionRequest }
