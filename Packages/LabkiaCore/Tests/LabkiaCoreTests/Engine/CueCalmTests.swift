import Foundation
import Testing
@testable import LabkiaCore

/// Pistas que se callan y no se repiten (LBK-060): cada comportamiento va detrás de un campo de `DetectorConfig`
/// que en `v0` conserva el de antes, así que aquí se encienden a mano.
@Suite struct CueCalmTests {
    typealias E = EngineTests

    /// Tras "uno dos tres" el silencio empieza en 3.08 s y la corta ("cuatro cinco") sale en 3.98 s; su eco
    /// estimado termina en 3.98 + 2 × 0.4 + 0.2 = 4.98 s. La media saldría en 5.48 s.
    static let silenceStart = 2.0 + 3 * 0.36
    static let cortaAt = silenceStart + 0.9

    static func config(cancel: Bool = false, max: Int = 3, cooldown: Double = 0) -> DetectorConfig {
        var config = DetectorConfig.v0
        config.cancelOnResumedVoice = cancel
        config.maxCuesPerEpisode = max
        config.cueCooldownSeconds = cooldown
        return config
    }

    static func cancelled(_ outputs: [(Double, EngineOutput)]) -> [Cue] {
        outputs.compactMap { if case .cancelled(let cue) = $0.1 { cue } else { nil } }
    }

    @Test func se_calla_cuando_vuelves_a_hablar() async throws {
        let speaker = FakeCueSpeaker()
        let engine = RehearsalEngine(segments: E.segments, speaker: speaker, config: Self.config(cancel: true))
        // Pasado el eco de la corta, el usuario dice algo fuera del guion ("eh"): el puntero no avanza.
        let events = SpeechScript(steps: SpeechScript.words("uno dos tres") + [.pause(5.1 - Self.silenceStart),
                                  .word("eh"), .pause(2)]).events()
        let outputs = try await E.run(engine, events)

        #expect(E.cues(outputs).map(\.1.level) == [CueLevel.corta])
        #expect(Self.cancelled(outputs).map(\.level) == [CueLevel.corta])
        #expect(await speaker.cancelCount == 1)
        // Se calla al oír la voz (audio), antes de que llegue la palabra reconocida.
        let cancelAt = try #require(outputs.first { if case .cancelled = $0.1 { true } else { false } }?.0)
        #expect(cancelAt < 5.1 + 0.3)
    }

    @Test func el_eco_de_la_pista_no_la_cancela() async throws {
        // El micrófono capta la corta (voz 0.6 s justo al sonar): es eco, la escalera sigue completa.
        let echoSpeaker = FakeCueSpeaker()
        let echo = SpeechScript(steps: SpeechScript.words("uno dos tres") + [.pause(Self.cortaAt + 0.02 - Self.silenceStart),
                                .noiseLevel(0.6, 0.15), .pause(3)]).events()
        let echoOutputs = try await E.run(RehearsalEngine(segments: E.segments, speaker: echoSpeaker,
                                                          config: Self.config(cancel: true)), echo)
        #expect(E.cues(echoOutputs).map(\.1.level) == [CueLevel.corta, CueLevel.media, CueLevel.larga])
        #expect(await echoSpeaker.cancelCount == 0)

        // La misma voz sostenida, pero pasado el fin de la pista: es el usuario, la pista se calla.
        let voiceSpeaker = FakeCueSpeaker()
        let voice = SpeechScript(steps: SpeechScript.words("uno dos tres") + [.pause(5.1 - Self.silenceStart),
                                 .noiseLevel(0.6, 0.15), .pause(3)]).events()
        let voiceOutputs = try await E.run(RehearsalEngine(segments: E.segments, speaker: voiceSpeaker,
                                                           config: Self.config(cancel: true)), voice)
        #expect(E.cues(voiceOutputs).map(\.1.level) == [CueLevel.corta])
        #expect(await voiceSpeaker.cancelCount == 1)
    }

    @Test func respeta_el_tope_de_pistas_por_traba() async throws {
        let events = SpeechScript(steps: SpeechScript.words("uno dos tres") + [.pause(6)]).events()

        let two = FakeCueSpeaker()
        let twoCues = E.cues(try await E.run(RehearsalEngine(segments: E.segments, speaker: two,
                                                             config: Self.config(max: 2)), events))
        #expect(twoCues.map(\.1.level) == [CueLevel.corta, CueLevel.media])
        #expect(await two.played.count == 2)

        let one = FakeCueSpeaker()
        let oneCues = E.cues(try await E.run(RehearsalEngine(segments: E.segments, speaker: one,
                                                             config: Self.config(max: 1)), events))
        #expect(oneCues.map(\.1.level) == [CueLevel.corta])
    }

    @Test func no_repite_pista_en_la_misma_oracion_durante_el_enfriamiento() async throws {
        // Corta en 3.98 s, retoma con "cuatro cinco" (sigue en la oración 0) y se vuelve a callar 8 s desde 5.0 s.
        // Sin enfriamiento habría una traba nueva a los 3 s (2.5 × la pausa mediana de 1.2 s), en 8.0 s.
        let events = SpeechScript(steps: SpeechScript.words("uno dos tres") + [.pause(1.2)]
                                  + SpeechScript.words("cuatro cinco") + [.pause(8)], lag: 0.3).events()

        let calm = E.cues(try await E.run(RehearsalEngine(segments: E.segments, speaker: FakeCueSpeaker(),
                                                          config: Self.config(cooldown: 30)), events))
        #expect(calm.map(\.1.level) == [CueLevel.corta])

        // Con 7 s de enfriamiento la traba nueva sí recibe ayuda, pero hasta 3.98 + 7 = 10.98 s.
        let later = E.cues(try await E.run(RehearsalEngine(segments: E.segments, speaker: FakeCueSpeaker(),
                                                           config: Self.config(cooldown: 7)), events))
        try #require(later.count >= 2)
        #expect(later[1].1.segmentIndex == 0 && later[1].1.startWord == 5 && later[1].1.level == .corta)
        #expect(abs(later[1].0 - (Self.cortaAt + 7)) < 0.021)
    }

    @Test func una_traba_real_tras_una_pista_falsa_recibe_ayuda() async throws {
        // Pista falsa en la oración 0 (el usuario solo pensaba: dice "eh" y sigue), luego una traba real en la 1.
        let speaker = FakeCueSpeaker()
        let engine = RehearsalEngine(segments: E.segments, speaker: speaker,
                                     config: Self.config(cancel: true, max: 2, cooldown: 30))
        let events = SpeechScript(steps: SpeechScript.words("uno dos tres") + [.pause(5.1 - Self.silenceStart), .word("eh")]
                                  + SpeechScript.words("cuatro cinco seis siete ocho nueve diez once doce trece")
                                  + [.pause(9)]).events()
        let outputs = try await E.run(engine, events)
        let cues = E.cues(outputs).map(\.1)

        #expect(Self.cancelled(outputs).first?.segmentIndex == 0)
        #expect(cues.map { [$0.segmentIndex, $0.startWord] } == [[0, 3], [1, 1], [1, 1]])
        #expect(cues.map(\.level) == [CueLevel.corta, CueLevel.corta, CueLevel.larga])
    }

    /// Las pistas que abren una traba (no los escalones): la primera y cada una después de un avance o cancelación.
    static func episodeStarts(_ outputs: [(Double, EngineOutput)]) -> [Cue] {
        var starts: [Cue] = []
        var open = false
        for (_, output) in outputs {
            switch output {
            case .cue(let cue, _): if !open { starts.append(cue) }; open = true
            case .cancelled, .advanced: open = false
            case .preview, .previewCleared: break   // el aviso visual no abre ni cierra una traba
            }
        }
        return starts
    }

    @Test func las_trabas_reales_reciben_ayuda_con_los_campos_encendidos() async throws {
        let segments = ScriptSegmenter.segment(try FixtureLoader.text("scripts/pitch-labkia.txt"))
        let timelines = [try FixtureLoader.pitchTimeline(), try FixtureLoader.timeline("eval/atasco-muletillas.json")]
        for config in [Self.config(cancel: true, max: 2, cooldown: 10), Self.config(cancel: true)] {
            for timeline in timelines {
                let outputs = try await E.run(RehearsalEngine(segments: segments, speaker: FakeCueSpeaker(),
                                                              config: config), timeline.events)
                let starts = Self.episodeStarts(outputs)
                #expect(starts.map { [$0.segmentIndex, $0.startWord] } == timeline.expected.map { [$0.segment, $0.word] },
                        "\(timeline.name) con \(config.maxCuesPerEpisode) pistas y \(config.cueCooldownSeconds) s")
                #expect(E.cues(outputs).count <= timeline.expected.count * config.maxCuesPerEpisode)
            }
        }
    }
}
