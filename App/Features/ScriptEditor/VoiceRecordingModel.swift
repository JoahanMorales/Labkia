import AVFoundation
import Foundation
import LabkiaCore
import Observation
import os
import Speech

/// «Grabar con mi voz» (LBK-066): el usuario lee el guion oración por oración; al callarse, la toma se guarda con el
/// inicio de cada palabra y pasa a la siguiente. La pantalla solo observa este modelo.
@MainActor @Observable
final class VoiceRecordingModel: Identifiable {
    enum Phase: Equatable {
        /// Antes de pedir permisos: la pantalla explica para qué son.
        case primer
        case denied
        case listening
        case processing
        /// La toma no sirvió: el mensaje dice por qué.
        case retry(String)
        case finished
    }

    private(set) var phase: Phase = .primer
    private(set) var index = 0
    /// Nivel del micrófono de 0 a 1, para el indicador.
    private(set) var level: Double = 0
    private(set) var recorded: Set<String>

    let segments: [Segment]
    var segment: Segment? { segments.indices.contains(index) ? segments[index] : nil }
    var recordedCount: Int { segments.filter { recorded.contains($0.stableID) }.count }

    private let store: RecordedVoiceStore
    private let recorder = VoiceTakeRecorder()
    private let log = Logger(subsystem: "com.labkia.app", category: "VoiceRecording")
    private var levels: [Double] = []
    private var heardVoice = false
    private var quietSeconds = 0.0
    private var takeSeconds = 0.0
    private var take = 0

    /// Silencio tras la voz que da por terminada la oración, y lo más que dura una toma.
    static let endSilenceSeconds = 1.2
    static let maxTakeSeconds = 30.0

    init(segments: [Segment], store: RecordedVoiceStore = RecordedVoiceStore()) {
        self.segments = segments
        self.store = store
        recorded = store.recordedIDs()
        // Empieza en la primera oración que falta por grabar.
        index = segments.firstIndex { !recorded.contains($0.stableID) } ?? 0
    }

    private var rawURL: URL { URL.temporaryDirectory.appending(path: "labkia-toma.caf") }
    private var polishedURL: URL { URL.temporaryDirectory.appending(path: "labkia-toma-lista.caf") }

    /// Pide micrófono y reconocimiento (hacen falta los dos) y empieza con la oración actual.
    func begin() async {
        guard await AVAudioApplication.requestRecordPermission() else { phase = .denied; return }
        var speech = SFSpeechRecognizer.authorizationStatus()
        if speech == .notDetermined {
            speech = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
            }
        }
        guard speech == .authorized else { phase = .denied; return }
        listen()
    }

    /// Vuelve a grabar la oración actual.
    func repeatTake() { listen() }

    /// Pasa a la siguiente oración sin grabar esta (queda con la voz sintetizada).
    func skip() {
        recorder.stop()
        advance()
    }

    /// Cierra la grabación (al salir de la pantalla).
    func stop() {
        take += 1
        recorder.stop()
        if phase == .listening || phase == .processing { phase = .primer }
        try? FileManager.default.removeItem(at: rawURL)
        try? FileManager.default.removeItem(at: polishedURL)
    }

    private func listen() {
        guard segment != nil else { phase = .finished; return }
        recorder.stop()
        take += 1
        let current = take
        levels = []
        heardVoice = false
        quietSeconds = 0
        takeSeconds = 0
        level = 0
        do {
            try recorder.start(to: rawURL) { [weak self] rms, seconds in
                Task { @MainActor in self?.heard(rms, seconds: seconds, take: current) }
            }
            phase = .listening
        } catch {
            log.error("grabar: \(error.localizedDescription)")
            phase = .retry("No se pudo usar el micrófono. Revisa que ninguna otra app lo esté usando.")
        }
    }

    /// Un bloque de audio (~20 ms): decide cuándo terminó la oración.
    private func heard(_ rms: Double, seconds: Double, take current: Int) {
        guard current == take, phase == .listening else { return }
        takeSeconds += seconds
        levels.append(rms)
        level = min(1, rms * 12)
        // El ruido de fondo: el nivel bajo de lo que va de la toma.
        let floor = levels.sorted()[levels.count / 5]
        let voiced = rms > max(0.012, floor * 3)
        if voiced {
            heardVoice = true
            quietSeconds = 0
        } else if heardVoice {
            quietSeconds += seconds
        }
        if (heardVoice && quietSeconds >= Self.endSilenceSeconds) || takeSeconds >= Self.maxTakeSeconds {
            recorder.stop()
            Task { await process(take: current) }
        }
    }

    private func process(take current: Int) async {
        guard let segment, current == take else { return }
        phase = .processing
        do {
            let raw = rawURL, polished = polishedURL
            let duration = try await Task.detached { try VoiceTakeRecorder.polish(raw, into: polished) }.value
            let heard = try await VoiceTakeRecorder.transcribe(polished)
            guard current == take else { return }
            guard let times = VoiceTimings.align(heard, to: segment.words, duration: duration) else {
                phase = .retry("No te entendí bien. Léela otra vez, completa y sin prisa.")
                return
            }
            try store.save(stableID: segment.stableID, audio: polished, wordStartTimes: times)
            recorded.insert(segment.stableID)
            advance()
        } catch VoiceTakeRecorder.Failure.emptyTake {
            phase = .retry("No se oyó nada. Acércate al micrófono y léela otra vez.")
        } catch VoiceTakeRecorder.Failure.recognitionTimedOut {
            guard current == take else { return }
            phase = .retry("El reconocimiento tardó demasiado. Léela otra vez.")
        } catch VoiceTakeRecorder.Failure.recognitionUnavailable {
            phase = .retry("El reconocimiento de voz en español no está disponible en este iPhone ahora.")
        } catch {
            log.error("toma: \(error.localizedDescription)")
            phase = .retry("No se pudo guardar esta oración. Léela otra vez.")
        }
    }

    private func advance() {
        guard let next = segments.indices.first(where: { $0 > index }) else {
            phase = .finished
            return
        }
        index = next
        listen()
    }

    #if DEBUG
    /// Estados fijos para capturas y vistas previas (sin micrófono).
    static func preview(_ phase: Phase, segments: [Segment], index: Int = 0, recorded: Int = 0, level: Double = 0.4)
        -> VoiceRecordingModel {
        let model = VoiceRecordingModel(segments: segments,
                                        store: RecordedVoiceStore(directory: URL.temporaryDirectory.appending(path: "labkia-voz-vacia")))
        model.phase = phase
        model.index = index
        model.level = level
        model.recorded = Set(segments.prefix(recorded).map(\.stableID))
        return model
    }
    #endif
}
