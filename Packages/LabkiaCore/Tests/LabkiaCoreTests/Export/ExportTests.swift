import Foundation
import Testing
@testable import LabkiaCore

@Suite struct ExportTests {
    /// Lo que se dijo fuera del guion en las pruebas; nunca debe salir en la exportación.
    static let improvised = ["jirafa", "jirafita", "tamales", "abuelita"]

    struct Stored {
        let store: InMemoryEventStore
        let session: Session
        let version: ScriptVersion
        let segments: [Segment]
    }

    /// Una línea de `Fixtures/` con improvisación agregada a media sesión: una corrección provisional → final,
    /// palabras inventadas, muletillas, "o sea" y una palabra partida ("lab kia").
    static func withImprovisation(_ timeline: Timeline) -> Timeline {
        var events = timeline.events
        let finals = events.enumerated().compactMap { i, e -> (Int, RecognizedWord)? in
            if case .word(let w) = e, w.isFinal { (i, w) } else { nil }
        }
        let (_, before) = finals[finals.count / 3]
        let after = finals[finals.count / 3 + 1].1
        let gap = (after.spokenAt - before.spokenAt) / 8
        func at(_ k: Int) -> Double { ((before.spokenAt + gap * Double(k)) * 1000).rounded() / 1000 }
        let extra: [RecognizedWord] = [
            RecognizedWord(text: "mi jirafita", isFinal: false, spokenAt: at(1), receivedAt: at(1) + 0.3),
            RecognizedWord(text: "mi jirafa", isFinal: true, spokenAt: at(1), receivedAt: at(1) + 0.6),
            RecognizedWord(text: "come tamales", isFinal: true, spokenAt: at(2), receivedAt: at(2) + 0.5),
            RecognizedWord(text: "eeeh", isFinal: true, spokenAt: at(3), receivedAt: at(3) + 0.5),
            RecognizedWord(text: "o sea", isFinal: true, spokenAt: at(4), receivedAt: at(4) + 0.5),
            RecognizedWord(text: "con mi abuelita", isFinal: true, spokenAt: at(5), receivedAt: at(5) + 0.5),
            RecognizedWord(text: "lab", isFinal: true, spokenAt: at(6), receivedAt: at(6) + 0.5),
            RecognizedWord(text: "kia", isFinal: true, spokenAt: at(7), receivedAt: at(7) + 0.5),
        ]
        events += extra.map { .word($0) }
        events.sort { $0.t < $1.t }
        var out = timeline
        out.events = events
        return out
    }

    /// Guarda la línea como lo haría el diario: sesión, contexto, versión del guion y un bloque del flujo.
    static func store(_ timeline: Timeline, script: String = "scripts/pitch-labkia.txt",
                      mode: SessionMode = .ensayo, status: SessionStatus = .completa) async throws -> Stored {
        let store = InMemoryEventStore()
        let text = try FixtureLoader.text(script)
        let segments = ScriptSegmenter.segment(text)
        let scriptID = UUID()
        let version = ScriptVersion(id: UUID(), scriptID: scriptID, text: text, segments: segments,
                                    createdAt: Date(timeIntervalSince1970: 1_798_000_000))
        let session = Session(id: UUID(), scriptID: scriptID, scriptVersionID: version.id, mode: mode,
                              startedAt: Date(timeIntervalSince1970: 1_798_000_100), timeZoneID: "America/Mexico_City",
                              endedAt: Date(timeIntervalSince1970: 1_798_000_300), status: status)
        let context = SessionContext(id: UUID(), sessionID: session.id, appVersion: "0.1.0",
                                     engineVersion: LabkiaCore.engineVersion, detectorConfig: .v0,
                                     deviceModel: "iPhone18,1", osVersion: "27.2", audioRoute: "integrado",
                                     recognizer: RecognizerInfo(api: "SpeechTranscriber", locale: "es-MX", onDevice: true))
        var frames: [AudioFrame] = []
        var words: [RecognizedWord] = []
        for event in timeline.events {
            switch event {
            case .level(let f): frames.append(f)
            case .word(let w): words.append(w)
            }
        }
        await store.upsert(Script(id: scriptID, title: "Mi pitch secreto", createdAt: version.createdAt,
                                  currentVersionID: version.id))
        await store.append(.scriptVersion(version))
        await store.upsert(session)
        await store.append(.sessionContext(context))
        await store.append(.streamChunk(StreamChunk(id: UUID(), sessionID: session.id, sequence: 0, frames: frames,
                                                    words: words)))
        return Stored(store: store, session: session, version: version, segments: segments)
    }

    static func wordEvents(_ timeline: Timeline) -> [RecognizedWord] {
        timeline.events.compactMap { if case .word(let w) = $0 { w } else { nil } }
    }

    @Test func exporta_sin_audio_ni_texto_libre() async throws {
        let line = Self.withImprovisation(try FixtureLoader.timeline("eval/improvisacion.json"))
        let saved = try await Self.store(line)
        let cue = CueEvent(id: UUID(), sessionID: saved.session.id, t: 12, segmentStableID: saved.segments[3].stableID,
                           segmentIndex: 99, wordIndex: 2, trigger: .silencio, silenceBefore: 1.4, maxLevel: .media,
                           resumed: true, secondsToResume: 0.9)
        await saved.store.append(.cueEvent(cue))
        await saved.store.append(.cueLabel(CueLabelEvent(id: UUID(), cueEventID: cue.id, sessionID: saved.session.id,
                                                         source: .implicita, label: .sobraba,
                                                         createdAt: Date(timeIntervalSince1970: 1_798_000_200))))
        await saved.store.append(.cueLabel(CueLabelEvent(id: UUID(), cueEventID: cue.id, sessionID: saved.session.id,
                                                         source: .usuario, label: .necesaria,
                                                         createdAt: Date(timeIntervalSince1970: 1_798_000_400))))

        let exported = try await TimelineExporter.export(sessionID: saved.session.id, store: saved.store, consent: true)
        let json = String(decoding: try TimelineExporter.encode(exported), as: UTF8.self).lowercased()

        for word in Self.improvised { #expect(!json.contains(word), "salió lo dicho fuera del guion: \(word)") }
        for id in [saved.session.id, saved.session.scriptID, saved.version.id] {
            #expect(!json.contains(id.uuidString.lowercased()), "salió un id del teléfono")
        }
        #expect(!json.contains("mi pitch secreto"))
        #expect(!json.contains("1798000"))                            // ninguna fecha absoluta
        // El flujo medido sale completo (no es audio); las palabras, solo las del guion, muletillas y marcas.
        let original = try await SessionJournal.timeline(for: saved.session.id, store: saved.store)
        let levels = { (t: Timeline) in t.events.filter { if case .level = $0 { true } else { false } } }
        #expect(levels(exported.timeline) == levels(original))
        let vocabulary = Set(saved.segments.flatMap(\.words))
        for token in Self.wordEvents(exported.timeline).flatMap({ TextNormalization.words(in: $0.text) }) {
            let known = token == exported.offScriptMark || ["eeeh", "o", "sea", "lab", "kia"].contains(token)   // "lab kia" se junta en "labkia"
                || vocabulary.contains { ScriptAligner.similar($0, token) }
            #expect(known, "palabra que no es del guion ni muletilla: \(token)")
        }
        // Las pistas salen con su posición por id estable y la etiqueta más reciente.
        #expect(exported.cues.count == 1)
        #expect(exported.cues.first?.segment == 3)
        #expect(exported.cues.first?.label == .necesaria)
        #expect(exported.cues.first?.labelSource == .usuario)
        #expect(exported.cues.first?.maxLevel == .media)
    }

    @Test func cambia_palabras_fuera_del_guion_por_una_marca() throws {
        let segments = ScriptSegmenter.segment("Te sabes tu exposición de memoria. Labkia te ayuda a ensayar.")
        let said = ["te", "sabes", "mi", "perro", "eh", "o", "sea", "tu exposición", "de memorias", "lab", "kia", "te"]
        let timeline = Timeline(name: "prueba", expected: [], events: said.enumerated().map { i, text in
            .word(RecognizedWord(text: text, isFinal: true, spokenAt: Double(i) * 0.3, receivedAt: Double(i) * 0.3 + 0.4))
        })

        let (redacted, mark) = TimelineExporter.redact(timeline, segments: segments)

        #expect(!mark.isEmpty)
        #expect(TextNormalization.normalize(mark) == mark)
        let vocabulary = Set(segments.flatMap(\.words))
        #expect(!vocabulary.contains { ScriptAligner.similar($0, mark) })
        #expect(Self.wordEvents(redacted).map(\.text)
                == ["te", "sabes", mark, mark, "eh", "o", "sea", "tu exposición", "de memoria", "lab", "kia", "te"])   // "memorias" sale como la del guion
        // Solo cambia el texto: tiempos, provisional/final y niveles quedan igual.
        #expect(Self.wordEvents(redacted).map(\.spokenAt) == Self.wordEvents(timeline).map(\.spokenAt))
        #expect(Self.wordEvents(redacted).map(\.receivedAt) == Self.wordEvents(timeline).map(\.receivedAt))
    }

    @Test(arguments: ["eval/improvisacion.json", "eval/atasco-muletillas.json", "timelines/pitch-labkia-dos-trabas.json"])
    func la_linea_exportada_se_reproduce_con_las_mismas_decisiones(_ fixture: String) async throws {
        let line = Self.withImprovisation(try FixtureLoader.timeline(fixture))
        let saved = try await Self.store(line)

        let exported = try await TimelineExporter.export(sessionID: saved.session.id, store: saved.store, consent: true)
        let original = try await SessionJournal.timeline(for: saved.session.id, store: saved.store)
        try #require(!exported.segments.isEmpty)

        #expect(exported.timeline.events != original.events)          // sí se redactó algo
        let mine = try await TimelineReplayer.replay(original, segments: saved.segments)
        let theirs = try await TimelineReplayer.replay(exported.timeline, segments: exported.segments,
                                                       config: exported.detectorConfig)
        #expect(theirs.cues == mine.cues)
        #expect(theirs.finalAlignment == mine.finalAlignment)
        if fixture != "eval/improvisacion.json" { #expect(!mine.cues.isEmpty) }   // hubo decisiones que comparar
    }

    @Test func no_exporta_sin_permiso_ni_sesiones_de_demostracion_o_en_curso() async throws {
        let line = try FixtureLoader.timeline("eval/atasco-muletillas.json")
        let saved = try await Self.store(line)
        await #expect(throws: ExportError.consentRequired) {
            try await TimelineExporter.export(sessionID: saved.session.id, store: saved.store, consent: false)
        }

        var demo = saved.session
        demo.id = UUID()
        demo.mode = .demostracion
        var live = saved.session
        live.id = UUID()
        live.status = .enCurso
        await saved.store.upsert(demo)
        await saved.store.upsert(live)
        let exportable = try await TimelineExporter.exportableSessions(store: saved.store)
        #expect(exportable.map(\.id) == [saved.session.id])
        await #expect(throws: ExportError.notExportable) {
            try await TimelineExporter.export(sessionID: demo.id, store: saved.store, consent: true)
        }
    }

    @Test func una_palabra_parecida_al_guion_sale_como_la_palabra_del_guion() async throws {
        // "perro" se parece a "pero" (a una letra): el alineador la toma como "pero", pero "perro" no se dijo en el guion.
        let segments = ScriptSegmenter.segment("Te sabes tu exposición pero de memoria. Labkia te ayuda a ensayar.")
        let said = ["te", "sabes", "tu", "exposicion", "perro", "de", "memorias"]
        let timeline = Timeline(name: "prueba", expected: [], events: said.enumerated().map { i, text in
            .word(RecognizedWord(text: text, isFinal: true, spokenAt: Double(i) * 0.3, receivedAt: Double(i) * 0.3 + 0.4))
        })
        let (redacted, _) = TimelineExporter.redact(timeline, segments: segments)
        #expect(Self.wordEvents(redacted).map(\.text) == ["te", "sabes", "tu", "exposicion", "pero", "de", "memoria"])

        // En una sesión completa: "perro" nunca sale y el alineador ve lo mismo palabra por palabra.
        var line = Self.withImprovisation(try FixtureLoader.timeline("eval/atasco-muletillas.json"))
        let finals = Self.wordEvents(line).filter(\.isFinal)
        let spot = finals[finals.count / 2]
        line.events.append(.word(RecognizedWord(text: "mi perro", isFinal: true, spokenAt: spot.spokenAt + 0.01,
                                                receivedAt: spot.receivedAt + 0.01)))
        line.events.sort { $0.t < $1.t }
        let saved = try await Self.store(line)
        let exported = try await TimelineExporter.export(sessionID: saved.session.id, store: saved.store, consent: true)
        let json = String(decoding: try TimelineExporter.encode(exported), as: UTF8.self).lowercased()
        #expect(!json.contains("perro"))
        let original = try await SessionJournal.timeline(for: saved.session.id, store: saved.store)
        var mine = ScriptAligner(segments: saved.segments)
        var theirs = ScriptAligner(segments: exported.segments, config: exported.detectorConfig)
        for (a, b) in zip(Self.wordEvents(original), Self.wordEvents(exported.timeline)) {
            #expect(theirs.advance(with: b) == mine.advance(with: a), "el alineador vio otra cosa en \(b.spokenAt)")
        }
    }
}
