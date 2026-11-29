import Foundation
import Testing
@testable import LabkiaCore

@Suite struct CuesTests {
    /// Oración 7 del pitch y la primera de precios, con palabras normalizadas como las da el segmentador.
    static let sopla = segment(0, "Cuando te quedas callado a media idea Labkia te sopla al oído las dos palabras que siguen para que retomes sin mirar la pantalla.")
    static let precios = segment(1, "Puedes ensayar tu primer guion completamente gratis.")

    static func segment(_ index: Int, _ text: String) -> Segment {
        Segment(index: index, stableID: "seg-\(index)", text: text, words: words(text))
    }

    /// Palabras normalizadas para fabricar datos de prueba (el segmentador real es LBK-004).
    static func words(_ text: String) -> [String] {
        text.split(separator: " ").map { token in
            token.lowercased().folding(options: .diacriticInsensitive, locale: nil).filter { $0.isLetter || $0.isNumber }
        }.filter { !$0.isEmpty }
    }

    static func at(_ segment: Int, _ word: Int) -> AlignmentState {
        AlignmentState(segmentIndex: segment, wordIndex: word, confidence: 1, pauseContext: .midSentence)
    }

    @Test func corta_son_las_dos_palabras_que_siguen_al_puntero() throws {
        let cue = try #require(CueLadder.next(after: nil, at: Self.at(0, 10), in: [Self.sopla, Self.precios]))

        #expect(cue.level == .corta)
        #expect(cue.segmentStableID == "seg-0")
        #expect(cue.startWord == 10)
        #expect(cue.wordCount == 2)
        #expect(cue.text == "al oído")
        #expect(!cue.anticipated)
    }

    @Test func al_inicio_de_oracion_corta_usa_dos_o_tres_palabras() throws {
        let dos = try #require(CueLadder.next(after: nil, at: Self.at(1, 0), in: [Self.sopla, Self.precios]))
        #expect(dos.text == "Puedes ensayar")

        let conArticulo = Self.segment(0, "Cuando el público aplaude, respiras.")
        let tres = try #require(CueLadder.next(after: nil, at: Self.at(0, 0), in: [conArticulo]))
        #expect(tres.wordCount == 3)
        #expect(tres.text == "Cuando el público")

        // Puntero al final de una oración: la pista es el inicio de la siguiente.
        let siguiente = try #require(CueLadder.next(after: nil, at: Self.at(0, Self.sopla.words.count),
                                                    in: [Self.sopla, Self.precios]))
        #expect(siguiente.segmentIndex == 1)
        #expect(siguiente.text == "Puedes ensayar")
    }

    @Test func cada_escalon_repite_desde_el_puntero_con_mas_palabras() throws {
        let segments = [Self.sopla, Self.precios]
        let corta = try #require(CueLadder.next(after: nil, at: Self.at(0, 10), in: segments))
        let media = try #require(CueLadder.next(after: corta.level, at: Self.at(0, 10), in: segments))
        let larga = try #require(CueLadder.next(after: media.level, at: Self.at(0, 10), in: segments))

        #expect([corta.level, media.level, larga.level] == [CueLevel.corta, CueLevel.media, CueLevel.larga])
        #expect([corta.startWord, media.startWord, larga.startWord] == [Int](repeating: 10, count: 3))
        #expect(media.wordCount == 5)
        #expect(media.text == "al oído las dos palabras")
        #expect(larga.text == "al oído las dos palabras que siguen para que retomes sin mirar la pantalla.")
        #expect(larga.wordCount == Self.sopla.words.count - 10)
    }

    @Test func la_escalera_termina_en_el_resto_de_la_oracion() throws {
        let segments = [Self.sopla]
        #expect(CueLadder.next(after: .larga, at: Self.at(0, 10), in: segments) == nil)

        // Quedan 3 palabras: la corta da 2; la media no cabe, da las 3 que quedan y ya es la larga.
        let nearEnd = Self.sopla.words.count - 3
        let corta = try #require(CueLadder.next(after: nil, at: Self.at(0, nearEnd), in: segments))
        #expect(corta.wordCount == 2)
        let resto = try #require(CueLadder.next(after: corta.level, at: Self.at(0, nearEnd), in: segments))
        #expect(resto.level == .larga)
        #expect(resto.wordCount == 3)
        #expect(resto.text == "mirar la pantalla.")
        #expect(CueLadder.next(after: resto.level, at: Self.at(0, nearEnd), in: segments) == nil)

        // Una oración corta que la corta ya cubre completa es la larga: no hay más escalones.
        let breve = Self.segment(0, "Cuando el público.")
        let todo = try #require(CueLadder.next(after: nil, at: Self.at(0, 0), in: [breve]))
        #expect(todo.level == .larga)
        #expect(todo.wordCount == 3)
        #expect(CueLadder.next(after: todo.level, at: Self.at(0, 0), in: [breve]) == nil)

        // Después de la última oración no hay nada que soplar.
        #expect(CueLadder.next(after: nil, at: Self.at(0, Self.sopla.words.count), in: segments) == nil)
    }

    @Test func con_prior_empieza_en_media_y_marca_anticipada() throws {
        let segments = [Self.sopla, Self.precios]
        let prior = PositionPrior(thresholdFactor: 0.6, startLevel: .media)
        let primera = try #require(CueLadder.next(after: nil, at: Self.at(0, 10), in: segments, prior: prior))
        #expect(primera.level == .media)
        #expect(primera.anticipated)
        let luego = try #require(CueLadder.next(after: primera.level, at: Self.at(0, 10), in: segments, prior: prior))
        #expect(luego.level == .larga)

        let soloUmbral = PositionPrior(thresholdFactor: 0.7, startLevel: .corta)
        let corta = try #require(CueLadder.next(after: nil, at: Self.at(0, 10), in: segments, prior: soloUmbral))
        #expect(corta.level == .corta)
        #expect(corta.anticipated)
    }

    @Test func el_builder_pide_un_audio_por_oracion_con_sus_palabras() {
        let requests = CueBuilder.build(segments: [Self.sopla, Self.precios])

        #expect(requests.map(\.segmentStableID) == ["seg-0", "seg-1"])
        #expect(requests[1].text == "Puedes ensayar tu primer guion completamente gratis.")
        #expect(requests[1].words == ["Puedes", "ensayar", "tu", "primer", "guion", "completamente", "gratis."])
        #expect(requests[0].words.count == Self.sopla.words.count)
    }
}
