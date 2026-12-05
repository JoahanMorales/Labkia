import AVFoundation
import Foundation
import LabkiaCore
import Observation
import os

/// Modo demostración (IDEA §4 plan B, §9): reproduce `pitch-labkia-dos-trabas.json` por el mismo `RehearsalEngine`
/// que el ensayo, a velocidad real y con las pistas audibles. Sin micrófono, sin permisos y sin red: es lo que ve el
/// revisor de la App Store. No guarda nada (una demostración nunca cuenta como ensayo).
@MainActor @Observable
final class DemoModel {
    enum Phase: Equatable {
        case preparing
        case playing
        case finished
        case failed(String)
    }

    static let scriptResource = "pitch-labkia"
    static let timelineResource = "pitch-labkia-dos-trabas"

    private(set) var phase: Phase = .preparing
    private(set) var segments: [Segment] = []
    private(set) var alignment: AlignmentState?
    private(set) var activeCue: Cue?
    private(set) var cueCount = 0
    /// Trabas de la reproducción (la primera pista de cada una; las subidas de escalón no cuentan).
    private(set) var stalls = 0
    private(set) var elapsed: Double = 0
    private(set) var duration: Double = 0

    private let log = Logger(subsystem: "com.labkia.app", category: "Demo")
    private var audioEngine: AVAudioEngine?
    private var speaker: SynthesizedCueSpeaker?
    private var playback: Task<Void, Never>?
    private var hideCue: Task<Void, Never>?
    /// Sube con cada `play()` y cada `stop()`: una preparación vieja no arranca el audio si ya saliste.
    private var run = 0
    /// Cuánto sigue a la vista la pista después de que retomas, para alcanzar a leerla.
    static let cueHoldSeconds = 1.5

    /// Prepara el audio de las pistas del pitch y reproduce la línea de tiempo desde el principio.
    func play() async {
        stop()
        let current = run
        phase = .preparing
        activeCue = nil
        elapsed = 0
        stalls = 0
        cueCount = 0
        do {
            let (segments, timeline) = try Self.loadBundle()
            self.segments = segments
            duration = timeline.events.last.map(Self.time) ?? 0
            alignment = AlignmentState()

            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
            try AVAudioSession.sharedInstance().setActive(true)
            let avEngine = AVAudioEngine()
            let speaker = SynthesizedCueSpeaker(engine: avEngine, directory: LabkiaStorage.cueAudioDirectory)
            _ = try await speaker.prepare(CueBuilder.build(segments: segments))
            // Si el usuario salió mientras se preparaba (la tarea de la vista se canceló), no arrancar el audio.
            try Task.checkCancellation()
            guard current == run else { return }
            audioEngine = avEngine
            self.speaker = speaker
            let engine = RehearsalEngine(segments: segments, speaker: speaker)

            phase = .playing
            playback = Task { [weak self] in
                let start = ContinuousClock.now
                for event in timeline.events {
                    let t = Self.time(event)
                    do { try await Task.sleep(until: start.advanced(by: .seconds(t)), clock: .continuous) } catch { return }
                    guard let self else { return }
                    self.elapsed = t
                    do {
                        switch event {
                        case .level(let frame): self.apply(try await engine.process(frame))
                        case .word(let word): self.apply(try await engine.process(word))
                        }
                    } catch {
                        self.log.error("evento: \(error.localizedDescription)")
                    }
                }
                guard let self, !Task.isCancelled else { return }
                self.activeCue = nil
                self.phase = .finished
            }
        } catch is CancellationError {
            return
        } catch {
            log.error("demo: \(error.localizedDescription)")
            phase = .failed("No se pudo abrir la demostración.")
        }
    }

    /// Salir o volver a empezar: corta la reproducción y el audio.
    func stop() {
        run += 1
        playback?.cancel()
        playback = nil
        hideCue?.cancel()
        if let speaker { Task { await speaker.cancel() } }
        audioEngine?.stop()
    }

    private func apply(_ outputs: [EngineOutput]) {
        for output in outputs {
            switch output {
            case .cue(let cue, let decision):
                hideCue?.cancel()
                activeCue = cue
                cueCount += 1
                if decision.trigger != nil { stalls += 1 }
            case .cancelled:
                hideCue?.cancel()
                hideCue = Task { [weak self] in
                    try? await Task.sleep(for: .seconds(Self.cueHoldSeconds))
                    guard !Task.isCancelled else { return }
                    self?.activeCue = nil
                }
            case .advanced(let state):
                alignment = state
            case .preview, .previewCleared:
                break   // la demostración corre con v0: sin aviso previo
            }
        }
    }

    private static func time(_ event: TimelineEvent) -> Double {
        switch event {
        case .level(let frame): frame.t
        case .word(let word): word.receivedAt
        }
    }

    /// El guion y la línea de tiempo vienen en el bundle (Fixtures, LBK-002): funciona en modo avión.
    static func loadBundle(_ bundle: Bundle = .main) throws -> ([Segment], Timeline) {
        guard let scriptURL = bundle.url(forResource: scriptResource, withExtension: "txt"),
              let timelineURL = bundle.url(forResource: timelineResource, withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let segments = ScriptSegmenter.segment(try String(contentsOf: scriptURL, encoding: .utf8))
        let timeline = try JSONDecoder().decode(Timeline.self, from: Data(contentsOf: timelineURL))
        return (segments, timeline)
    }

    #if DEBUG
    /// Un instante fijo de la demostración para capturas (sin audio).
    static func preview(at segment: Int, word: Int, cue: Cue?, elapsed: Double) -> DemoModel {
        let model = DemoModel()
        model.segments = (try? loadBundle().0) ?? []
        model.phase = .playing
        model.alignment = AlignmentState(segmentIndex: segment, wordIndex: word)
        model.activeCue = cue
        model.elapsed = elapsed
        model.duration = 160
        return model
    }
    #endif
}
