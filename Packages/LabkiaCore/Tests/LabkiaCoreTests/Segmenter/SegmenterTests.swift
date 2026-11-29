import Foundation
import Testing
@testable import LabkiaCore

@Suite struct SegmenterTests {
    @Test func parte_por_punto_y_signos_de_interrogacion() {
        let segments = ScriptSegmenter.segment("Hola a todos. ¿Listos para empezar? ¡Vamos! Esto es Labkia.")

        #expect(segments.map(\.text) == ["Hola a todos.", "¿Listos para empezar?", "¡Vamos!", "Esto es Labkia."])
        #expect(segments.map(\.index) == [0, 1, 2, 3])
        #expect(segments[1].words == ["listos", "para", "empezar"])
        #expect(segments[3].words == ["esto", "es", "labkia"])
        #expect(ScriptSegmenter.segment("Dije que no. Y luego sí.").count == 2)
        #expect(ScriptSegmenter.segment("Lo pensé... Luego decidí.").count == 2)
        #expect(ScriptSegmenter.segment("Lo pensé... y luego decidí.").count == 1)
    }

    @Test func conserva_abreviaturas_sin_partir() {
        let text = "El Sr. Pérez y la Dra. Gómez llegaron. Usa p. ej. el núm. 5 del guion. Cuesta 3.5 pesos, etc. y nada más."
        let segments = ScriptSegmenter.segment(text)

        #expect(segments.count == 3)
        #expect(segments.first?.words == ["el", "sr", "perez", "y", "la", "dra", "gomez", "llegaron"])
        #expect(segments.last?.text == "Cuesta 3.5 pesos, etc. y nada más.")
    }

    @Test func marca_inicio_de_seccion_en_linea_en_blanco() throws {
        let segments = ScriptSegmenter.segment("Uno. Dos.\n\nTres.\nCuatro.\n\n\nCinco sin punto\n\nSeis.")
        #expect(segments.map(\.isSectionStart) == [true, false, true, false, true, true])
        #expect(segments[4].text == "Cinco sin punto")

        let pitch = ScriptSegmenter.segment(try FixtureLoader.text("scripts/pitch-labkia.txt"))
        #expect(pitch.count == 20)
        #expect(pitch.filter(\.isSectionStart).map(\.index) == [0, 3, 9, 14, 17])
        #expect(pitch[6].words[9] == "sopla")
        #expect(pitch[6].words[10] == "al")
    }

    @Test func marca_pausas_naturales_en_comas() {
        #expect(ScriptSegmenter.segment("Pegas tu guion, tocas Ensayar y hablas.").first?.pausePoints == [2])
        #expect(ScriptSegmenter.segment("Uno: dos; tres, cuatro.").first?.pausePoints == [0, 1, 2])
        #expect(ScriptSegmenter.segment("Sin pausas aquí.").first?.pausePoints == [])
    }

    @Test func la_misma_oracion_conserva_su_id_al_editar_el_guion() {
        let before = ScriptSegmenter.segment("Te sabes tu guion. Llegas al frente. Te sabes tu guion.")
        let after = ScriptSegmenter.segment("Te sabes tu guion. Llegas al escenario. ¡Te sabes tu GUIÓN!")

        #expect(Set(before.map(\.stableID)).count == 3)          // dos oraciones idénticas no comparten id
        #expect(after[0].stableID == before[0].stableID)
        #expect(after[1].stableID != before[1].stableID)         // la que cambió empieza de cero
        #expect(after[2].stableID == before[2].stableID)         // mayúsculas, acentos y signos no cuentan
        #expect(ScriptSegmenter.segment("Te sabes tu guion.")[0].stableID == before[0].stableID)
    }
}
