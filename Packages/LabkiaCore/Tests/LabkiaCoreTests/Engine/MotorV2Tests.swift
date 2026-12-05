import Foundation
import Testing
@testable import LabkiaCore

/// Motor v2 (`docs/research/2026-12-04-motor-v2.md` §3): cada cambio va detrás de un campo de `DetectorConfig` que en
/// `v0` y `v1` conserva el comportamiento de antes.
@Suite struct MotorV2Tests {
    typealias E = EngineTests

    // MARK: v0 y v1 no cambian

    /// Todas las salidas del motor en una línea por salida: instante, tipo, oración, palabra y escalón.
    static func fingerprint(_ outputs: [(Double, EngineOutput)]) -> [String] {
        outputs.map { t, output in
            let time = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), t)
            if case .cue(let cue, let decision) = output {
                return "\(time) cue \(cue.segmentIndex) \(cue.startWord) \(cue.wordCount) \(cue.level.rawValue) "
                    + "\(decision.trigger?.rawValue ?? "-")"
            }
            if case .cancelled(let cue) = output { return "\(time) cancelled \(cue.segmentIndex) \(cue.startWord)" }
            if case .advanced(let state) = output { return "\(time) advanced \(state.segmentIndex) \(state.wordIndex)" }
            return "\(time) otra"
        }
    }

    /// FNV-1a de 64 bits: estable entre corridas y plataformas (`hashValue` no lo es).
    static func fnv(_ lines: [String]) -> String {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in lines.joined(separator: "\n").utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        return String(hash, radix: 16)
    }

    /// Las líneas de tiempo de `Fixtures/timelines` y `Fixtures/eval`, más las sintéticas de `CueCalmTests`.
    static func allRuns(_ config: DetectorConfig) async throws -> [String] {
        var lines: [String] = []
        let repository = FixtureLoader.fixturesDirectory.deletingLastPathComponent()
        for folder in ["timelines", "eval"] {
            let directory = FixtureLoader.url(folder)
            let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
                .filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
            for file in files {
                let timeline = try JSONDecoder().decode(Timeline.self, from: Data(contentsOf: file))
                guard let script = timeline.script else { continue }
                let segments = ScriptSegmenter.segment(
                    try String(contentsOf: repository.appendingPathComponent(script), encoding: .utf8))
                let priors = TimelineReplayer.priorProvider(for: timeline, segments: segments, config: config)
                let engine = RehearsalEngine(segments: segments, speaker: FakeCueSpeaker(), config: config, priors: priors)
                lines.append("# \(folder)/\(file.lastPathComponent)")
                lines += fingerprint(try await E.run(engine, timeline.events))
            }
        }
        let start = CueCalmTests.silenceStart
        let synthetic: [[SpeechScript.Step]] = [
            SpeechScript.words("uno dos tres") + [.pause(6)],
            SpeechScript.words("uno dos tres") + [.pause(5.1 - start), .word("eh"), .pause(2)],
            SpeechScript.words("uno dos tres") + [.pause(CueCalmTests.cortaAt + 0.02 - start), .noiseLevel(0.6, 0.15), .pause(3)],
            SpeechScript.words("uno dos tres") + [.pause(5.1 - start), .noiseLevel(0.6, 0.15), .pause(3)],
            SpeechScript.words("uno dos tres") + [.pause(1.2)] + SpeechScript.words("cuatro cinco") + [.pause(8)],
            SpeechScript.words("uno dos tres") + [.pause(5.1 - start), .word("eh")]
                + SpeechScript.words("cuatro cinco seis siete ocho nueve diez once doce trece") + [.pause(9)],
        ]
        for (n, steps) in synthetic.enumerated() {
            let engine = RehearsalEngine(segments: E.segments, speaker: FakeCueSpeaker(), config: config)
            lines.append("# sintética \(n)")
            lines += fingerprint(try await E.run(engine, SpeechScript(steps: steps).events()))
        }
        return lines
    }

    @Test func v0_y_v1_deciden_exactamente_igual_que_antes_del_motor_v2() async throws {
        // Huellas tomadas con el motor de `main` (bfe2779), antes de cualquier cambio de v2.
        let v0 = try await Self.allRuns(.v0)
        let v1 = try await Self.allRuns(.v1)
        #expect(Self.fnv(v0) == "1fa3ddd421295f0b", "v0: \(v0.count) líneas · \(Self.fnv(v0))")
        #expect(Self.fnv(v1) == "8a835e8c3fcac39f", "v1: \(v1.count) líneas · \(Self.fnv(v1))")
    }

    // MARK: Configuración

    @Test func v2_enciende_todo_y_v0_y_v1_lo_dejan_apagado() throws {
        for config in [DetectorConfig.v0, .v1] {
            #expect(!config.escalateFromCueEnd)
            #expect(config.bargeInLevelFactor == 0)
            #expect(config.previewFraction == 0)
        }
        let v2 = DetectorConfig.v2
        #expect(v2.version == "v2")
        #expect(v2.midSentenceFloorSeconds == 0.8)
        #expect(v2.medianPauseFactor == 2.5)
        #expect(v2.naturalPauseThresholdSeconds == 1.2)
        #expect(v2.sentenceEndThresholdSeconds == 1.8)
        #expect(v2.maxRecognitionWaitSeconds == 1.0)
        #expect(v2.stallSeconds == 2.0)
        #expect(v2.escalationDelaySeconds == 2.0)
        #expect(v2.escalateFromCueEnd)
        #expect(v2.cancelOnResumedVoice)
        #expect(v2.bargeInLevelFactor == 0.5)
        #expect(v2.previewFraction == 0.5)
        #expect(v2.maxCuesPerEpisode == 2)
        #expect(v2.cueCooldownSeconds == 4.0)
    }

    @Test func v2_va_y_vuelve_por_json_y_una_configuracion_vieja_lee_los_campos_nuevos_apagados() throws {
        let v2 = try JSONDecoder().decode(DetectorConfig.self, from: JSONEncoder().encode(DetectorConfig.v2))
        #expect(v2 == .v2)
        // Un v1 guardado antes del motor v2 (sin los campos nuevos) se sigue leyendo como v1.
        var json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(DetectorConfig.v1)) as? [String: Any])
        for key in ["escalateFromCueEnd", "bargeInLevelFactor", "previewFraction"] {
            #expect(json[key] != nil, "\(key) debe guardarse")
            json[key] = nil
        }
        let old = try JSONDecoder().decode(DetectorConfig.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(old == .v1)
    }

    // MARK: 1 y 2: la subida de escalón espera al fin de la pista

    /// v0 con los campos de v2 que se piden encendidos, para que los tiempos sigan siendo los de `CueCalmTests`.
    static func config(fromEnd: Bool = false, delay: Double = 1.5, cancel: Bool = false, bargeIn: Double = 0,
                       preview: Double = 0) -> DetectorConfig {
        var config = DetectorConfig.v0
        config.escalateFromCueEnd = fromEnd
        config.escalationDelaySeconds = delay
        config.cancelOnResumedVoice = cancel
        config.bargeInLevelFactor = bargeIn
        config.previewFraction = preview
        return config
    }

    @Test func no_sube_de_escalon_antes_de_2_s_tras_el_fin_de_la_pista() async throws {
        let events = SpeechScript(steps: SpeechScript.words("uno dos tres") + [.pause(8)]).events()
        let cues = E.cues(try await E.run(RehearsalEngine(segments: E.segments, speaker: FakeCueSpeaker(),
                                                          config: Self.config(fromEnd: true, delay: 2.0)), events))
        try #require(cues.count >= 2)
        #expect(cues.map(\.1.level).starts(with: [CueLevel.corta, CueLevel.media]))
        // La corta ("cuatro cinco") dura 2 × 0.4 s estimados: la media llega 0.8 + 2.0 s después de que empezó.
        #expect(cues[1].0 - cues[0].0 >= 2.8 - 0.021)
        #expect(abs(cues[1].0 - cues[0].0 - 2.8) < 0.021)

        // Contando desde el inicio (como v0), la misma espera daría la media a los 2.0 s.
        let fromStart = E.cues(try await E.run(RehearsalEngine(segments: E.segments, speaker: FakeCueSpeaker(),
                                                               config: Self.config(delay: 2.0)), events))
        try #require(fromStart.count >= 2)
        #expect(abs(fromStart[1].0 - fromStart[0].0 - 2.0) < 0.021)
    }

    @Test func con_la_duracion_real_larga_no_sube_antes() async throws {
        let speaker = TimedCueSpeaker(seconds: 3.0)
        let events = SpeechScript(steps: SpeechScript.words("uno dos tres") + [.pause(10)]).events()
        let cues = E.cues(try await E.run(RehearsalEngine(segments: E.segments, speaker: speaker,
                                                          config: Self.config(fromEnd: true, delay: 2.0)), events))
        try #require(cues.count >= 2)
        // La pista dura 3 s de verdad (no los 0.8 s estimados): la media espera 3 + 2 s.
        #expect(cues[1].0 - cues[0].0 >= 5.0 - 0.021)
        #expect(abs(cues[1].0 - cues[0].0 - 5.0) < 0.021)
        #expect(await speaker.asked.first == cues[0].1)
    }

    // MARK: 3: se calla si hablas encima

    @Test func la_voz_fuerte_durante_la_pista_la_cancela() async throws {
        // Justo al sonar la corta el usuario habla al nivel de su voz (0.15): dentro de la ventana de eco.
        let speaker = FakeCueSpeaker()
        let events = SpeechScript(steps: SpeechScript.words("uno dos tres")
                                  + [.pause(CueCalmTests.cortaAt + 0.02 - CueCalmTests.silenceStart),
                                     .noiseLevel(0.6, 0.15), .pause(1.5)]).events()
        // (Tras callarse, 1.5 + 0.5 s de silencio no alcanzan para una traba nueva: 2.5 × la pausa mediana de 0.92 s.)
        let outputs = try await E.run(RehearsalEngine(segments: E.segments, speaker: speaker,
                                                      config: Self.config(cancel: true, bargeIn: 0.5)), events)
        #expect(E.cues(outputs).map(\.1.level) == [CueLevel.corta])
        #expect(CueCalmTests.cancelled(outputs).map(\.level) == [CueLevel.corta])
        #expect(await speaker.cancelCount == 1)
        let cancelAt = try #require(outputs.first { if case .cancelled = $0.1 { true } else { false } }?.0)
        #expect(cancelAt < CueCalmTests.cortaAt + 0.02 + 0.25 + 0.05)
    }

    @Test func la_voz_debil_eco_no_cancela_la_pista() async throws {
        // El micrófono capta la corta débil (0.05: sobre el umbral de silencio, bajo la mitad de la voz de 0.15) y
        // termina antes de que acabe la ventana de eco (3.98 + 0.8 + 0.2 = 4.98 s).
        let speaker = FakeCueSpeaker()
        let events = SpeechScript(steps: SpeechScript.words("uno dos tres")
                                  + [.pause(CueCalmTests.cortaAt + 0.02 - CueCalmTests.silenceStart),
                                     .noiseLevel(0.5, 0.05), .pause(4)]).events()
        let outputs = try await E.run(RehearsalEngine(segments: E.segments, speaker: speaker,
                                                      config: Self.config(cancel: true, bargeIn: 0.5)), events)
        #expect(E.cues(outputs).map(\.1.level) == [CueLevel.corta, CueLevel.media, CueLevel.larga])
        #expect(await speaker.cancelCount == 0)
    }

    // MARK: 4: aviso visual temprano

    static func previews(_ outputs: [(Double, EngineOutput)]) -> [(Double, Cue)] {
        outputs.compactMap { if case .preview(let cue) = $0.1 { ($0.0, cue) } else { nil } }
    }

    static func cleared(_ outputs: [(Double, EngineOutput)]) -> [Cue] {
        outputs.compactMap { if case .previewCleared(let cue) = $0.1 { cue } else { nil } }
    }

    /// Lo que guardó la sesión, sin ids: tipo de registro, y oración, palabra, escalón e instante de cada pista.
    static func recorded(_ config: DetectorConfig, _ events: [TimelineEvent],
                         speaker: FakeCueSpeaker) async throws -> ([(Double, EngineOutput)], [String]) {
        let clock = FakeClock()
        let store = InMemoryEventStore()
        let session = SessionBuilder.session(startedAt: clock.now, status: .enCurso)
        let recorder = SessionRecorder(store: store, clock: clock, session: session, config: config)
        let engine = RehearsalEngine(segments: E.segments, speaker: speaker, recorder: recorder, config: config)
        let outputs = try await E.run(engine, events)
        try await engine.finish(at: events.last?.t ?? 0)
        let records = await store.records(sessionID: session.id).map { record -> String in
            switch record {
            case .cueEvent(let e): "pista \(e.t) \(e.segmentIndex) \(e.wordIndex) \(e.maxLevel.rawValue) \(e.trigger.rawValue)"
            case .candidate(let c): "candidato \(c.decision.t) \(c.segmentIndex) \(c.wordIndex) \(c.decision.shouldCue)"
            case .sessionContext: "contexto"
            case .streamChunk: "diario"
            case .cueLabel(let l): "etiqueta \(l.label.rawValue)"
            case .scriptVersion: "versión"
            }
        }
        return (outputs, records)
    }

    @Test func el_aviso_previo_sale_una_vez_antes_de_la_pista_y_no_se_registra() async throws {
        let events = SpeechScript(steps: SpeechScript.words("uno dos tres") + [.pause(6)]).events()
        let withSpeaker = FakeCueSpeaker(), withoutSpeaker = FakeCueSpeaker()
        let (outputs, records) = try await Self.recorded(Self.config(preview: 0.5), events, speaker: withSpeaker)
        let (plain, plainRecords) = try await Self.recorded(Self.config(), events, speaker: withoutSpeaker)

        let previews = Self.previews(outputs)
        let cues = E.cues(outputs)
        try #require(previews.count == 1)
        try #require(!cues.isEmpty)
        // A la mitad del umbral de 0.9 s, mucho antes de la pista, y con las mismas palabras.
        #expect(abs(previews[0].0 - (CueCalmTests.silenceStart + 0.45)) < 0.021)
        #expect(previews[0].0 < cues[0].0)
        #expect(previews[0].1 == cues[0].1)
        // No suena ni se guarda: la voz y la sesión quedan igual que sin aviso.
        #expect(await withSpeaker.played == withoutSpeaker.played)
        #expect(records == plainRecords)
        #expect(E.cues(plain).map(\.0) == cues.map(\.0))
        #expect(Self.cleared(outputs).isEmpty)
    }

    @Test func el_aviso_previo_se_retira_si_vuelve_la_voz() async throws {
        // Se calla 0.6 s (pasa la mitad del umbral, no el umbral) y sigue con "cuatro".
        let events = SpeechScript(steps: SpeechScript.words("uno dos tres") + [.pause(0.6)]
                                  + SpeechScript.words("cuatro") + [.pause(0.3)]).events()
        let outputs = try await E.run(RehearsalEngine(segments: E.segments, speaker: FakeCueSpeaker(),
                                                      config: Self.config(preview: 0.5)), events)
        let previews = Self.previews(outputs)
        try #require(!previews.isEmpty)
        #expect(Self.cleared(outputs).first == previews[0].1)
        // Se retira al volver la voz, antes de que avance el puntero y antes de cualquier otro aviso.
        let kinds = outputs.map { output -> String in
            switch output.1 {
            case .preview: "aviso"
            case .previewCleared: "retiro"
            case .advanced: "avance"
            case .cue: "pista"
            case .cancelled: "cancelada"
            }
        }
        #expect(kinds.drop { $0 == "avance" }.starts(with: ["aviso", "retiro", "avance"]))   // tras "uno dos tres"
        // El silencio final (0.3 + 0.5 s) es otro silencio: su aviso ya apunta a la palabra que sigue a "cuatro".
        #expect(previews.dropFirst().allSatisfy { $0.1.startWord == 4 })
        #expect(E.cues(outputs).isEmpty)
    }
}

/// Voz de pistas que informa una duración fija para cada pista (`CueSpeaking.duration(of:)`).
actor TimedCueSpeaker: CueSpeaking {
    let seconds: Double
    private(set) var asked: [Cue] = []

    init(seconds: Double) { self.seconds = seconds }

    func prepare(_ requests: [CueAudioRequest]) async throws -> [SegmentAudio] { [] }
    func play(_ cue: Cue) async {}
    func cancel() async {}
    func duration(of cue: Cue) async -> Double? {
        asked.append(cue)
        return seconds
    }
}
