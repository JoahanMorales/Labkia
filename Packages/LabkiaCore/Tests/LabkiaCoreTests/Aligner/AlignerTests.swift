import Foundation
import Testing
@testable import LabkiaCore

@Suite struct AlignerTests {
    static let pitch: [Segment] = ScriptSegmenter.segment((try? FixtureLoader.text("scripts/pitch-labkia.txt")) ?? "")

    /// Dice las palabras de `text` una tras otra a partir de `start`, 0.3 s cada una; cada palabra llega 0.5 s después.
    @discardableResult
    static func say(_ text: String, to aligner: inout ScriptAligner, from start: Double = 10) -> AlignmentState {
        var state = aligner.state
        for (i, token) in text.split(separator: " ").enumerated() {
            let spoken = start + Double(i) * 0.3
            state = aligner.advance(with: RecognizedWord(text: String(token), isFinal: false, spokenAt: spoken,
                                                         receivedAt: spoken + 0.5))
        }
        return state
    }

    @Test func avanza_con_palabras_exactas() throws {
        var aligner = ScriptAligner(segments: Self.pitch)
        #expect(aligner.state.segmentIndex == 0 && aligner.state.wordIndex == 0)
        let three = Self.say("te sabes tu", to: &aligner)
        #expect(three.segmentIndex == 0 && three.wordIndex == 3)
        #expect(three.pauseContext == .midSentence)
        let end = Self.say("exposición de memoria llegas al frente y de repente tu mente se queda en blanco",
                           to: &aligner, from: 11)
        #expect(end.segmentIndex == 1 && end.wordIndex == 0)
        #expect(end.pauseContext == .sentenceEnd)
        #expect(end.confidence > 0.5)

        // La línea de tiempo del pitch, con provisionales, finales y retraso: en cada silencio marcado el puntero
        // está donde dice la fixture.
        let timeline = try FixtureLoader.pitchTimeline()
        var follower = ScriptAligner(segments: Self.pitch)
        var atMark: [String: AlignmentState] = [:]
        let marks = try #require(timeline.marks)
        for event in timeline.events {
            if case .word(let word) = event { follower.advance(with: word) }
            // Se mira el puntero 1.0 s dentro de cada silencio, cuando ya llegaron las palabras atrasadas.
            for mark in marks where abs(event.t - (mark.start + 1.0)) < 0.011 && atMark[mark.kind] == nil {
                atMark[mark.kind] = follower.state(at: mark.start + 1.0)
            }
        }
        let natural = try #require(atMark["pausa_natural_fin_de_oracion"])
        #expect(natural.segmentIndex == 3 && natural.wordIndex == 0 && natural.pauseContext == .sentenceEnd)
        let stall = try #require(atMark["traba_media_oracion"])
        #expect(stall.segmentIndex == 6 && stall.wordIndex == 10 && stall.pauseContext == .midSentence)
        let transition = try #require(atMark["traba_transicion"])
        #expect(transition.segmentIndex == 14 && transition.wordIndex == 0 && transition.pauseContext == .sentenceEnd)
    }

    @Test func tolera_una_palabra_cambiada() {
        // Oración 6 (segment 5): "La app escucha tu voz, sigue tu texto palabra por palabra y sabe exactamente en qué parte vas."
        var aligner = ScriptAligner(segments: Self.pitch, startingAt: 5)
        #expect(aligner.state.segmentIndex == 5 && aligner.state.wordIndex == 0)
        // "sabe" → "conoce" y un error del reconocedor ("ezcucha"): el puntero sigue y llega al final.
        let end = Self.say("la app ezcucha tu voz sigue tu texto palabra por palabra y conoce exactamente en qué parte vas",
                           to: &aligner, from: 12)
        #expect(end.segmentIndex == 6 && end.wordIndex == 0)

        // "Labkia" reconocido en dos pedazos.
        var split = ScriptAligner(segments: ScriptSegmenter.segment("Labkia es una app."))
        let joined = Self.say("lab kia es una", to: &split, from: 1)
        #expect(joined.wordIndex == 3)
    }

    @Test func no_salta_mas_de_dos_oraciones() {
        // Límite de oraciones: con oraciones cortas, todo cabe en las 30 palabras siguientes.
        let short = ScriptSegmenter.segment("Abeja blanca. Cereza dulce. Elefante fuerte. Girasol hermoso. Iguana juguetona.")
        var aligner = ScriptAligner(segments: short)
        let far = Self.say("girasol hermoso", to: &aligner)               // tres oraciones adelante: no salta
        #expect(far.segmentIndex == 0 && far.wordIndex == 0)
        let near = Self.say("elefante fuerte", to: &aligner, from: 12)    // dos adelante: sí llega
        #expect(near.segmentIndex == 3 && near.wordIndex == 0)

        // Límite de palabras: en el pitch, una frase de la oración 6 está fuera de las 30 siguientes.
        var pitch = ScriptAligner(segments: Self.pitch)
        Self.say("te sabes tu exposición", to: &pitch)
        let outside = Self.say("sigue tu texto palabra por palabra", to: &pitch, from: 11)
        #expect(outside.segmentIndex == 0 && outside.wordIndex == 4)
        // Terminando la oración 1, una frase del inicio de la oración 3 (dos adelante, dentro de 30) sí llega.
        Self.say("de memoria llegas al frente y de repente tu mente se queda en blanco", to: &pitch, from: 14)
        let jump = Self.say("las tarjetas y los teleprompters", to: &pitch, from: 20)
        #expect(jump.segmentIndex == 2 && jump.wordIndex == 5)
    }

    @Test func ignora_muletillas_pero_las_cuenta() {
        var aligner = ScriptAligner(segments: Self.pitch)
        let before = Self.say("te sabes eeeh este", to: &aligner)
        #expect(before.wordIndex == 2)
        #expect(before.fillersSinceAdvance == 2)
        let after = Self.say("tu exposición", to: &aligner, from: 12)
        #expect(after.wordIndex == 4)
        #expect(after.fillersSinceAdvance == 0)

        // "este" que sí está en el guion no es muletilla.
        var custom = ScriptAligner(segments: ScriptSegmenter.segment("Este guion es tuyo."))
        let real = Self.say("este guion", to: &custom)
        #expect(real.wordIndex == 2)
        #expect(real.fillersSinceAdvance == 0)
    }

    @Test func reporta_cuanto_lleva_sin_avanzar() {
        var aligner = ScriptAligner(segments: Self.pitch)
        Self.say("te sabes tu", to: &aligner, from: 10)       // "tu" se dijo en 10.6
        #expect(abs(aligner.state(at: 13.6).secondsWithoutAdvance - 3.0) < 1e-9)
        // Repetir la última palabra ("tu tu tu") cuenta como atasco, no como avance.
        let stuck = Self.say("tu tu", to: &aligner, from: 13)
        #expect(stuck.wordIndex == 3)
        #expect(stuck.fillersSinceAdvance == 2)
        #expect(abs(aligner.state(at: 14.6).secondsWithoutAdvance - 4.0) < 1e-9)
        // Las palabras finales repetidas (mismo spokenAt) no cuentan dos veces.
        let final = aligner.advance(with: RecognizedWord(text: "tu", isFinal: true, spokenAt: 13.3, receivedAt: 15))
        #expect(final.fillersSinceAdvance == 2)
    }

    static let talk = ScriptSegmenter.segment(
        "Hola a todos y bienvenidos a nuestra presentación de hoy. Vamos a hablar de la importancia del ensayo en voz alta.")

    @Test func ordena_por_spoken_at_aunque_lleguen_desordenadas() {
        var aligner = ScriptAligner(segments: Self.talk)
        // "a" (dicha en 1.3) llega después de "todos" (dicha en 1.6): se procesa en el orden en que se dijeron.
        for (text, spoken) in [("hola", 1.0), ("todos", 1.6), ("a", 1.3), ("y", 1.9), ("bienvenidos", 2.2)] {
            aligner.advance(with: RecognizedWord(text: text, isFinal: false, spokenAt: spoken, receivedAt: 2.5))
        }
        #expect(aligner.state.segmentIndex == 0 && aligner.state.wordIndex == 5)
        // Una corrección del reconocedor (mismo spokenAt, otro texto) también se reprocesa en su lugar.
        var corrected = ScriptAligner(segments: Self.talk)
        for (text, spoken) in [("hola", 1.0), ("a", 1.3), ("todas", 1.6), ("y", 1.9)] {
            corrected.advance(with: RecognizedWord(text: text, isFinal: false, spokenAt: spoken, receivedAt: 2.5))
        }
        corrected.advance(with: RecognizedWord(text: "todos", isFinal: true, spokenAt: 1.6, receivedAt: 3))
        #expect(corrected.state.wordIndex == 4)
    }

    @Test func repetir_una_frase_desde_el_inicio_no_adelanta_el_puntero() {
        var aligner = ScriptAligner(segments: Self.talk)
        Self.say("hola a todos y bienvenidos a nuestra presentación de hoy vamos a hablar de la importancia",
                 to: &aligner, from: 1)
        #expect(aligner.state.segmentIndex == 1 && aligner.state.wordIndex == 6)
        let repeated = Self.say("vamos a hablar de la importancia", to: &aligner, from: 10)
        #expect(repeated.segmentIndex == 1 && repeated.wordIndex == 6)
        #expect(repeated.fillersSinceAdvance == 6)
        let onward = Self.say("del ensayo", to: &aligner, from: 13)
        #expect(onward.wordIndex == 8)
        #expect(onward.fillersSinceAdvance == 0)
        // "o sea" es una muletilla.
        let filler = Self.say("o sea", to: &aligner, from: 15)
        #expect(filler.wordIndex == 8)
    }

    @Test func una_palabra_improvisada_corta_no_salta_adelante() {
        // Al empezar la oración 6 (segment 5) improvisa "y esto lo digo con mis propias palabras". El "y" está 11
        // palabras adelante en el guion; un "tu" reciente no basta como contexto para saltar hasta ahí.
        var aligner = ScriptAligner(segments: Self.pitch, startingAt: 4)
        Self.say("pegas tu guion tocas ensayar y hablas como si ya estuvieras frente a tu público", to: &aligner, from: 1)
        #expect(aligner.state.segmentIndex == 5 && aligner.state.wordIndex == 0)
        let improvised = Self.say("y esto lo digo con mis propias palabras", to: &aligner, from: 7)
        #expect(improvised.segmentIndex == 5 && improvised.wordIndex == 0)
        let back = Self.say("la app escucha tu voz", to: &aligner, from: 10)
        #expect(back.segmentIndex == 5 && back.wordIndex == 5)
        #expect(back.fillersSinceAdvance == 0)
    }
}
