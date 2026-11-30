import Foundation
import Testing
@testable import LabkiaCore

/// LBK-059: siglas, números y tramos que el reconocedor no transcribe (feedback en iPhone, 2026-11-30).
/// El guion es sintético (`Fixtures/eval/siglas-y-nombre-largo.txt`): oración 2 (segment 1) con el nombre de una ley
/// de 16 palabras y su sigla "(LFPDPPCD)" en la palabra 21; "mejor conocida como la ley de datos en compras" sigue.
@Suite struct AlignerSiglaTests {
    static let script: [Segment] = ScriptSegmenter.segment(
        (try? FixtureLoader.text("eval/siglas-y-nombre-largo.txt")) ?? "")
    static let longName = "desde enero aplicamos la ley federal para la protección de los datos de las persona "
        + "en los procesos de compras directa"

    @Test func no_se_atora_en_una_sigla_deletreada() async throws {
        // La sesión completa por el motor: lo lee de corrido y el reconocedor deletrea la sigla. Ninguna pista.
        let timeline = try FixtureLoader.timeline("eval/siglas-y-nombre-largo.json")
        let result = try await TimelineReplayer.replay(timeline, segments: Self.script)
        #expect(result.cues.isEmpty, "pistas de sobra: \(result.cues)")
        #expect(result.finalAlignment.segmentIndex == Self.script.count - 1)

        // Solo el alineador: tras la sigla deletreada, "mejor" lo lleva justo después de la sigla.
        var aligner = ScriptAligner(segments: Self.script, startingAt: 1)
        AlignerTests.say(Self.longName, to: &aligner, from: 1)
        #expect(aligner.state.segmentIndex == 1 && aligner.state.wordIndex == 21)
        let spelled = AlignerTests.say("ele efe pe de pe pe ce de", to: &aligner, from: 10)
        #expect(spelled.segmentIndex == 1 && spelled.wordIndex == 21)
        let after = AlignerTests.say("mejor conocida como la ley", to: &aligner, from: 13)
        #expect(after.segmentIndex == 1 && after.wordIndex == 27)
    }

    @Test func avanza_despues_de_un_tramo_irreconocible() {
        // Un número que el reconocedor dice con palabras: lo que sigue ("y la ley") coincide con el guion y el
        // puntero avanza ahí, aunque sean palabras cortas, sin esperar a juntar contexto nuevo.
        var aligner = ScriptAligner(segments: ScriptSegmenter.segment("El costo total es 1,250,000 y la ley lo cubre."))
        AlignerTests.say("el costo total es", to: &aligner, from: 1)
        #expect(aligner.state.wordIndex == 4)
        AlignerTests.say("un millón doscientos cincuenta mil", to: &aligner, from: 3)
        let onward = AlignerTests.say("y la ley", to: &aligner, from: 5)
        #expect(onward.wordIndex == 8)
        #expect(onward.fillersSinceAdvance == 0)

        // Igual con una sigla partida en pedazos por el reconocedor ("lf pdp pcd").
        var split = ScriptAligner(segments: Self.script, startingAt: 1)
        AlignerTests.say(Self.longName, to: &split, from: 1)
        AlignerTests.say("lf pdp pcd", to: &split, from: 10)
        let next = AlignerTests.say("mejor conocida como", to: &split, from: 12)
        #expect(next.segmentIndex == 1 && next.wordIndex == 25)
    }

    @Test func no_salta_a_una_aparicion_posterior_de_una_palabra_comun() {
        // En la sigla dice "o sea, como les decía": el "como" de "mejor conocida como" está 3 palabras adelante,
        // pero ninguna palabra reciente confirma ese contexto. El puntero se queda en la sigla.
        var aligner = ScriptAligner(segments: Self.script, startingAt: 1)
        AlignerTests.say(Self.longName, to: &aligner, from: 1)
        AlignerTests.say("ele efe pe de pe pe ce de", to: &aligner, from: 10)
        let aside = AlignerTests.say("o sea como les decía", to: &aligner, from: 13)
        #expect(aside.segmentIndex == 1 && aside.wordIndex == 21)
        let back = AlignerTests.say("mejor conocida como la ley de datos", to: &aligner, from: 15)
        #expect(back.segmentIndex == 1 && back.wordIndex == 29)
        #expect(back.fillersSinceAdvance == 0)
    }

    @Test func lo_dicho_en_una_sigla_no_cuenta_como_muletilla() {
        // Las letras de la sigla que suenan como palabras recién dichas ("de") no son muletilla ni repetición.
        var aligner = ScriptAligner(segments: Self.script, startingAt: 1)
        AlignerTests.say(Self.longName, to: &aligner, from: 1)
        let spelled = AlignerTests.say("ele efe pe de pe pe ce de", to: &aligner, from: 10)
        #expect(spelled.fillersSinceAdvance == 0)

        // Dentro de un paréntesis de varias palabras tampoco: repite "de" y "la" mientras lee "(Anexo B-7)".
        var paren = ScriptAligner(segments: ScriptSegmenter.segment(
            "Lo dice la regla de la casa (Anexo B-7) y nadie la discute."))
        AlignerTests.say("lo dice la regla de la casa", to: &paren, from: 1)
        let inside = AlignerTests.say("anexo de la be siete", to: &paren, from: 4)
        #expect(inside.fillersSinceAdvance == 0)

        // Una muletilla de verdad ("eeeh") sí cuenta aunque esté en la sigla: un atasco real ahí debe dar pista.
        let real = AlignerTests.say("eeeh mmm", to: &aligner, from: 14)
        #expect(real.fillersSinceAdvance == 2)
    }
}

extension AlignerSiglaTests {
    @Test func avanza_despues_de_un_apellido_que_el_reconocedor_destroza() {
        // Un tramo sin marca (ni sigla, ni número, ni paréntesis): lo dicho antes sigue confirmando lo que sigue.
        var aligner = ScriptAligner(segments: ScriptSegmenter.segment("Firmamos con Wojciechowski y la ley lo permite."))
        AlignerTests.say("firmamos con", to: &aligner, from: 1)
        AlignerTests.say("voy check of ski", to: &aligner, from: 3)
        let onward = AlignerTests.say("y la ley", to: &aligner, from: 5)
        #expect(onward.wordIndex == 6)
    }
}
