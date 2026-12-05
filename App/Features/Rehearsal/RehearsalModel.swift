import AVFoundation
import Foundation
import LabkiaCore
import Observation
import os
import Speech
import UIKit

/// Qué se ensaya: un guion completo o un plan de práctica (LBK-024 lo usa para «lo difícil» y el calentamiento).
struct RehearsalRequest: Sendable {
    var scriptID: UUID
    var version: ScriptVersion
    var mode: SessionMode = .ensayo
    var planID: UUID? = nil
    /// La oración donde empieza (índice desde 0).
    var startingAt: Int = 0
}

/// El ensayo en vivo (IDEA §4 pasos 2 a 4). Une micrófono → `RehearsalEngine` ← reconocedor, y la voz de las pistas;
/// guarda la sesión con `SessionRecorder` y el diario con `SessionJournal`. La pantalla solo observa este modelo.
@MainActor @Observable
final class RehearsalModel: Identifiable {
    enum Phase: Equatable {
        /// Antes de pedir permisos: la pantalla explica para qué son.
        case primer
        /// El micrófono fue negado: no se puede ensayar.
        case denied
        case preparing
        /// Los primeros 2 s: mide el ruido de fondo (IDEA §5.1).
        case calibrating
        case rehearsing
        case finishing
        case finished
        case failed(String)
    }

    private(set) var phase: Phase = .primer
    private(set) var alignment: AlignmentState?
    /// Hasta qué palabra se resalta: lo confirmado más el avance anticipado mientras hablas (LBK-056).
    private(set) var displayedWord = 0
    private var anticipation = ReadingAnticipation()
    private var lastFrameT: Double?
    private(set) var activeCue: Cue?
    /// Aviso previo del motor v2: las palabras que vendrían en la pista, sin sonido. La pista lo reemplaza; se
    /// retira si vuelves a hablar o avanza el puntero.
    private(set) var previewCue: Cue?
    /// Cambia con cada pista nueva o subida de escalón (dispara el háptico).
    private(set) var cueCount = 0
    private(set) var elapsed: Double = 0
    private(set) var recognitionAvailable = true
    private(set) var interrupted = false
    private(set) var session: Session?
    /// Cómo llega la pista (LBK-061): la pantalla la elige y la recuerda; aquí solo se pasa a la voz.
    private(set) var cueMode: CueOutputMode = .voice
    private var cueVolume = CueOutput.defaultVolume

    let request: RehearsalRequest
    var segments: [Segment] { request.version.segments }

    static let calibrationSeconds = 2.0

    private let store: any EventStore
    private let log = Logger(subsystem: "com.labkia.app", category: "Rehearsal")
    private var audioEngine: AVAudioEngine?
    private var audio: EngineAudioInput?
    private var recognizer: OnDeviceSpeechRecognizer?
    private var speaker: SynthesizedCueSpeaker?
    private var engine: RehearsalEngine?
    private var tasks: [Task<Void, Never>] = []
    private var lastT: Double = 0

    init(request: RehearsalRequest, store: any EventStore) {
        self.request = request
        self.store = store
    }

    // MARK: Permisos

    /// Si ya se decidieron los permisos, empieza directo; si no, se queda en `.primer` para explicar antes de pedirlos.
    func appear() async {
        guard phase == .primer else { return }
        switch AVAudioApplication.shared.recordPermission {
        case .granted where SFSpeechRecognizer.authorizationStatus() != .notDetermined: await start()
        case .denied: phase = .denied
        default: break
        }
    }

    /// Tocar «Empezar» en la pantalla previa: pide micrófono y reconocimiento, y arranca.
    func requestPermissionsAndStart() async {
        guard await AVAudioApplication.requestRecordPermission() else { phase = .denied; return }
        if SFSpeechRecognizer.authorizationStatus() == .notDetermined {
            _ = await withCheckedContinuation { (continuation: CheckedContinuation<SFSpeechRecognizerAuthorizationStatus, Never>) in
                SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
            }
        }
        await start()
    }

    // MARK: Ensayo

    private func start() async {
        phase = .preparing
        do {
            let avEngine = AVAudioEngine()
            let speaker = SynthesizedCueSpeaker(engine: avEngine, directory: LabkiaStorage.cueAudioDirectory)
            let audio = EngineAudioInput(engine: avEngine)
            let recognizer = OnDeviceSpeechRecognizer()
            await audio.setBufferForwarder { buffer in recognizer.feed(buffer) }
            let speechAuthorized = SFSpeechRecognizer.authorizationStatus() == .authorized
            recognitionAvailable = speechAuthorized ? await recognizer.isAvailable() : false

            let session = Session(id: Self.newID(), scriptID: request.scriptID, scriptVersionID: request.version.id,
                                  mode: request.mode, planID: request.planID, startedAt: Date(),
                                  timeZoneID: TimeZone.current.identifier)
            let recorder = SessionRecorder(store: store, clock: SystemClock(), session: session)
            try await recorder.start()
            let journal = SessionJournal(store: store, clock: SystemClock())
            try await journal.begin(session: session, context: context(for: session, recognizer: recognizer))
            let engine = RehearsalEngine(segments: segments, speaker: speaker, recorder: recorder, journal: journal, config: .v2,
                                         priors: try await priors(), recognitionAvailable: recognitionAvailable,
                                         startingAt: request.startingAt)
            await speaker.preload(upcomingIDs(from: request.startingAt))

            self.audioEngine = avEngine
            self.audio = audio
            self.recognizer = recognizer
            self.speaker = speaker
            await speaker.setOutput(cueMode, volume: cueVolume)
            self.engine = engine
            self.session = session
            alignment = await engine.alignment

            let frames = try await audio.start()
            let words = recognitionAvailable ? try await recognizer.start() : nil
            phase = .calibrating
            tasks.append(Task { [weak self] in
                for await frame in frames {
                    guard let self, let engine = self.engine else { return }
                    self.lastT = frame.t
                    self.elapsed = frame.t
                    if self.phase == .calibrating, frame.t >= Self.calibrationSeconds { self.phase = .rehearsing }
                    self.anticipate(frame)
                    do { self.apply(try await engine.process(frame)) } catch { self.log.error("frame: \(error)") }
                }
            })
            if let words {
                tasks.append(Task { [weak self] in
                    for await word in words {
                        guard let self, let engine = self.engine else { return }
                        do { self.apply(try await engine.process(word)) } catch { self.log.error("word: \(error)") }
                    }
                })
            }
            tasks.append(Task { [weak self] in
                for await event in audio.events {
                    guard let self else { return }
                    if event == .interrupted {
                        self.interrupted = true
                        await self.finish(status: .interrumpida)
                    }
                }
            })
        } catch {
            log.error("start: \(error.localizedDescription)")
            await stopAudio()
            phase = .failed("No se pudo empezar el ensayo. Revisa que ninguna otra app esté usando el micrófono.")
        }
    }

    /// Voz o solo pantalla y el volumen de la pista; vale antes de empezar y a media función.
    func setCueOutput(mode: CueOutputMode, volume: Double) {
        cueMode = mode
        cueVolume = volume
        if let speaker { Task { await speaker.setOutput(mode, volume: volume) } }
    }

    private func apply(_ outputs: [EngineOutput]) {
        for output in outputs {
            switch output {
            case .cue(let cue, _):
                activeCue = cue
                previewCue = nil
                cueCount += 1
            case .cancelled:
                activeCue = nil
            case .preview(let cue):
                previewCue = cue
            case .previewCleared:
                previewCue = nil
            case .advanced(let state):
                let previous = alignment?.segmentIndex
                alignment = state
                anticipation.confirm(segment: state.segmentIndex, word: state.wordIndex,
                                     position: position(segment: state.segmentIndex, word: state.wordIndex), at: lastT)
                displayedWord = anticipation.displayedWord
                if previous != state.segmentIndex, let speaker {
                    let ids = upcomingIDs(from: state.segmentIndex)
                    Task { await speaker.preload(ids) }
                }
            }
        }
    }

    private func anticipate(_ frame: AudioFrame) {
        let segment = alignment?.segmentIndex ?? 0
        let words = segments.first { $0.index == segment }?.words.count ?? 0
        let seconds = min(0.1, max(0, frame.t - (lastFrameT ?? frame.t)))
        lastFrameT = frame.t
        anticipation.frame(rms: frame.rms, at: frame.t, seconds: seconds, calibrating: phase == .calibrating,
                           wordsInSegment: words)
        if anticipation.segment == segment, anticipation.displayedWord != displayedWord {
            displayedWord = anticipation.displayedWord
        }
    }

    /// Posición de una palabra en todo el guion (para medir el ritmo entre oraciones).
    private func position(segment: Int, word: Int) -> Int {
        segments.filter { $0.index < segment }.reduce(0) { $0 + $1.words.count } + word
    }

    /// Tocar Terminar (o una interrupción): guarda la sesión y apaga el audio.
    func finish(status: SessionStatus = .completa) async {
        guard phase == .calibrating || phase == .rehearsing || phase == .preparing else { return }
        phase = .finishing
        tasks.forEach { $0.cancel() }
        tasks = []
        await stopAudio()
        do {
            session = try await engine?.finish(at: lastT, status: status) ?? session
            phase = .finished
        } catch {
            log.error("finish: \(error.localizedDescription)")
            phase = .failed("No se pudo guardar el final del ensayo. Lo que llevabas sí quedó guardado.")
        }
    }

    private func stopAudio() async {
        await speaker?.cancel()
        await recognizer?.stop()
        await audio?.stop()
        audioEngine?.stop()
    }

    // MARK: Apoyo

    private func upcomingIDs(from index: Int) -> [String] {
        segments.filter { $0.index >= index && $0.index < index + 3 }.map(\.stableID)
    }

    /// Capa 2: dónde se ha trabado antes en este guion (`TroubleMap` desde las sesiones guardadas).
    private func priors() async throws -> PriorProvider {
        var map = TroubleMap()
        let covered = Set(segments.map(\.stableID))
        for session in try await store.sessions(scriptID: request.scriptID).sorted(by: { $0.startedAt < $1.startedAt }) {
            let records = try await store.records(sessionID: session.id)
            let cues = records.compactMap { record -> CueEvent? in
                if case .cueEvent(let cue) = record { cue } else { nil }
            }
            map.update(session: session, cues: cues, scriptID: request.scriptID, covered: covered, labels: records)
        }
        return map.provider(scriptID: request.scriptID)
    }

    private func context(for session: Session, recognizer: OnDeviceSpeechRecognizer) -> SessionContext {
        let info = Bundle.main.infoDictionary
        let version = "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
        return SessionContext(id: Self.newID(), sessionID: session.id, appVersion: version, engineVersion: "v0",
                              detectorConfig: .v2, deviceModel: UIDevice.current.model,
                              osVersion: UIDevice.current.systemVersion, audioRoute: EngineAudioInput.currentRoute,
                              recognizer: recognitionAvailable
                                  ? RecognizerInfo(api: recognizer.api, locale: "es-MX", onDevice: true) : nil)
    }

    private static func newID() -> UUID {
        var generator = SystemRandomNumberGenerator()
        return RecordID.make(at: Date(), using: &generator)
    }

    #if DEBUG
    /// Estados fijos para capturas y vistas previas (sin micrófono).
    static func preview(_ phase: Phase, request: RehearsalRequest, cue: Cue? = nil, previewCue: Cue? = nil,
                        segment: Int = 0, word: Int = 0, elapsed: Double = 0, recognition: Bool = true) -> RehearsalModel {
        let model = RehearsalModel(request: request, store: InMemoryEventStore())
        model.phase = phase
        model.activeCue = cue
        model.previewCue = previewCue
        model.elapsed = elapsed
        model.recognitionAvailable = recognition
        model.alignment = AlignmentState(segmentIndex: segment, wordIndex: word)
        model.displayedWord = word
        return model
    }
    #endif
}
