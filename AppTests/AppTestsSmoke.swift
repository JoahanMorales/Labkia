import Foundation
import LabkiaCore
import Testing
@testable import Labkia

/// Prueba de humo de la app: el bundle trae lo que la App Store y el modo demostración necesitan.
@Suite struct AppTestsSmoke {
    @Test func la_app_enlaza_el_nucleo() {
        #expect(!LabkiaCore.engineVersion.isEmpty)
    }

    @Test func el_bundle_trae_los_permisos_y_el_manifiesto_de_privacidad() throws {
        let info = try #require(Bundle.main.infoDictionary)
        #expect((info["NSMicrophoneUsageDescription"] as? String)?.isEmpty == false)
        #expect((info["NSSpeechRecognitionUsageDescription"] as? String)?.isEmpty == false)
        #expect((info["UIBackgroundModes"] as? [String]) == ["audio"])
        #expect(info["ITSAppUsesNonExemptEncryption"] as? Bool == false)
        #expect(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy") != nil)
    }

    @Test func el_bundle_trae_la_linea_de_tiempo_de_la_demo() throws {
        let url = try #require(Bundle.main.url(forResource: "pitch-labkia-dos-trabas", withExtension: "json"))
        let timeline = try JSONDecoder().decode(Timeline.self, from: Data(contentsOf: url))
        #expect(timeline.expected.count == 2)
        #expect(Bundle.main.url(forResource: "pitch-labkia", withExtension: "txt") != nil)
        #expect(Bundle.main.url(forResource: "make_pitch_timeline", withExtension: "py") == nil)
    }
}
