import Foundation
import Testing
@testable import LabkiaCore

/// Sintetiza el flujo de un orador: niveles cada 20 ms y palabras que llegan con retraso.
struct SpeechScript {
    enum Step { case word(String), pause(Double), noiseLevel(Double, Double) }
    var steps: [Step]
    var lag: Double = 0.5

    func events() -> [TimelineEvent] {
        var frames: [AudioFrame] = []
        var words: [RecognizedWord] = []
        var t = 0.0
        func addFrames(_ seconds: Double, rms: Double) {
            for _ in 0..<Int((seconds / 0.02).rounded()) {
                frames.append(AudioFrame(t: (t * 100).rounded() / 100, rms: rms))
                t += 0.02
            }
        }
        addFrames(2.0, rms: 0.01)                                 // calibración
        for step in steps {
            switch step {
            case .word(let text):
                let start = (t * 100).rounded() / 100
                addFrames(0.3, rms: 0.15)
                words.append(RecognizedWord(text: text, isFinal: false, spokenAt: start, receivedAt: start + lag))
                addFrames(0.06, rms: 0.045)                       // hueco entre palabras: no es silencio
            case .pause(let seconds):
                addFrames(seconds, rms: 0.01)
            case .noiseLevel(let seconds, let rms):
                addFrames(seconds, rms: rms)
            }
        }
        addFrames(0.5, rms: 0.01)
        let all = frames.map { (TimelineEvent.level($0), 0) } + words.map { (TimelineEvent.word($0), 1) }
        return all.sorted { ($0.0.t, $0.1) < ($1.0.t, $1.1) }.map(\.0)
    }

    static func words(_ text: String) -> [Step] { text.split(separator: " ").map { .word(String($0)) } }
}

@Suite struct EngineTests {
    static let segments = ScriptSegmenter.segment(
        "Uno dos tres cuatro cinco seis siete ocho nueve diez once doce. Trece catorce quince dieciseis.")

    /// Corre los eventos por el motor y devuelve las salidas con el instante en que salieron.
    static func run(_ engine: RehearsalEngine, _ events: [TimelineEvent]) async throws -> [(Double, EngineOutput)] {
        var outputs: [(Double, EngineOutput)] = []
        for event in events {
            switch event {
            case .level(let frame): for o in try await engine.process(frame) { outputs.append((frame.t + 0.02, o)) }
            case .word(let word): for o in try await engine.process(word) { outputs.append((word.receivedAt, o)) }
            }
        }
        return outputs
    }

    static func cues(_ outputs: [(Double, EngineOutput)]) -> [(Double, Cue)] {
        outputs.compactMap { if case .cue(let cue, _) = $0.1 { ($0.0, cue) } else { nil } }
    }

    @Test func emite_corta_media_y_larga_si_sigue_la_traba() async throws {
        let speaker = FakeCueSpeaker()
        let engine = RehearsalEngine(segments: Self.segments, speaker: speaker)
        let events = SpeechScript(steps: SpeechScript.words("uno dos tres") + [.pause(6)]).events()
        let cues = Self.cues(try await Self.run(engine, events))

        try #require(cues.count == 3)
        #expect(cues.map(\.1.level) == [CueLevel.corta, CueLevel.media, CueLevel.larga])
        #expect(cues.allSatisfy { $0.1.startWord == 3 && $0.1.segmentIndex == 0 })
        let silenceStart = 2.0 + 3 * 0.36
        #expect(abs(cues[0].0 - (silenceStart + 0.9)) < 0.021)    // sin pausas previas: mínimo de 0.9 s
        #expect(abs(cues[1].0 - cues[0].0 - 1.5) < 0.021)
        #expect(abs(cues[2].0 - cues[1].0 - 1.5) < 0.021)
        #expect(await speaker.played.count == 3)                    // después de la larga, nada más
    }

    @Test func cancela_la_pista_si_el_puntero_avanza() async throws {
        let speaker = FakeCueSpeaker()
        let engine = RehearsalEngine(segments: Self.segments, speaker: speaker)
        let events = SpeechScript(steps: SpeechScript.words("uno dos tres") + [.pause(1.2)] + SpeechScript.words("cuatro cinco"),
                                  lag: 0.3).events()
        let outputs = try await Self.run(engine, events)

        #expect(Self.cues(outputs).map(\.1.level) == [CueLevel.corta])
        #expect(outputs.contains { if case .cancelled(let c) = $0.1 { c.level == .corta } else { false } })
        #expect(await speaker.cancelCount == 1)
    }

    @Test func no_se_cancela_con_el_audio_de_su_propia_pista() async throws {
        let speaker = FakeCueSpeaker()
        let engine = RehearsalEngine(segments: Self.segments, speaker: speaker)
        // Tras la corta, el micrófono capta la pista (nivel de voz) 0.6 s, pero el usuario no dice nada.
        let silenceStart = 2.0 + 3 * 0.36
        let echoAt = silenceStart + 0.9 + 0.02
        let events = SpeechScript(steps: SpeechScript.words("uno dos tres") + [.pause(echoAt - silenceStart),
                                  .noiseLevel(0.6, 0.15), .pause(3)]).events()
        let outputs = try await Self.run(engine, events)

        #expect(Self.cues(outputs).map(\.1.level) == [CueLevel.corta, CueLevel.media, CueLevel.larga])
        #expect(await speaker.cancelCount == 0)
    }

    @Test func espera_palabras_atrasadas_antes_de_decidir_el_tipo_de_pausa() async throws {
        // "doce." cierra la oración, pero el reconocedor la entrega 1.3 s después de empezar a decirse (1.0 s
        // dentro del silencio). Sin esperar, a los 0.9 s parecería media oración y daría una pista falsa.
        let speech = SpeechScript.words("uno dos tres cuatro cinco seis siete ocho nueve diez once doce") + [.pause(1.4)]
            + SpeechScript.words("trece")
        let events = SpeechScript(steps: speech, lag: 1.3).events()
        let patient = FakeCueSpeaker()
        let outputs = try await Self.run(RehearsalEngine(segments: Self.segments, speaker: patient), events)
        #expect(Self.cues(outputs).isEmpty)

        // Sin reconocimiento, decide solo con el audio (no puede saber que era fin de oración).
        let deaf = FakeCueSpeaker()
        let audioOnly = try await Self.run(RehearsalEngine(segments: Self.segments, speaker: deaf, recognitionAvailable: false),
                                           SpeechScript(steps: [.word("x"), .pause(1.4)]).events())
        #expect(Self.cues(audioOnly).count == 1)
    }

    @Test func registra_cada_pista_en_la_sesion() async throws {
        let clock = FakeClock()
        let store = InMemoryEventStore()
        let session = SessionBuilder.session(startedAt: clock.now, status: .enCurso)
        let recorder = SessionRecorder(store: store, clock: clock, session: session)
        try await recorder.start()
        let pitch = try FixtureLoader.pitchTimeline()
        let segments = ScriptSegmenter.segment(try FixtureLoader.text("scripts/pitch-labkia.txt"))
        let engine = RehearsalEngine(segments: segments, speaker: FakeCueSpeaker(), recorder: recorder)
        let outputs = try await Self.run(engine, pitch.events)
        try await engine.finish(at: pitch.events.last!.t)

        let records = await store.records(sessionID: session.id)
        let events = records.compactMap { if case .cueEvent(let e) = $0 { e } else { nil } }
        #expect(events.map { [$0.segmentIndex, $0.wordIndex] } == pitch.expected.map { [$0.segment, $0.word] })
        #expect(events.allSatisfy { $0.maxLevel == .corta && $0.resumed && $0.trigger == .silencio })
        #expect(Self.cues(outputs).count == 2)
        // La pausa natural de la oración 3 quedó como momento candidato sin pista.
        let candidates = records.compactMap { if case .candidate(let c) = $0 { c } else { nil } }
        #expect(candidates.contains { !$0.decision.shouldCue && $0.segmentIndex == 3 && $0.wordIndex == 0 })
        #expect(await store.sessions(scriptID: nil).first?.status == .completa)
    }
}
