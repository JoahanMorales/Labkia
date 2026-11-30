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

    /// App Store (ITMS-91053): la app usa `UserDefaults` en Release, así que el manifiesto declara el motivo CA92.1.
    @Test func el_manifiesto_declara_userdefaults_con_ca92_1() throws {
        let url = try #require(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let manifest = try #require(try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil)
            as? [String: Any])
        let apis = try #require(manifest["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        let defaults = apis.first { $0["NSPrivacyAccessedAPIType"] as? String == "NSPrivacyAccessedAPICategoryUserDefaults" }
        #expect(defaults?["NSPrivacyAccessedAPITypeReasons"] as? [String] == ["CA92.1"])
        #expect(manifest["NSPrivacyTracking"] as? Bool == false)
    }

    /// Ajustes muestra el commit exacto del build; el script de `project.yml` lo escribe en el Info.plist.
    @Test func el_info_plist_trae_el_commit_del_build() throws {
        let info = try #require(Bundle.main.infoDictionary)
        let commit = try #require(info["LabkiaCommit"] as? String)
        #expect(commit.range(of: #"^[0-9a-f]{7,}\*?$"#, options: .regularExpression) != nil)
        #expect(AppVersion.current.label.contains(commit))
    }

    @Test func el_bundle_trae_la_linea_de_tiempo_de_la_demo() throws {
        let url = try #require(Bundle.main.url(forResource: "pitch-labkia-dos-trabas", withExtension: "json"))
        let timeline = try JSONDecoder().decode(Timeline.self, from: Data(contentsOf: url))
        #expect(timeline.expected.count == 2)
        #expect(Bundle.main.url(forResource: "pitch-labkia", withExtension: "txt") != nil)
        #expect(Bundle.main.url(forResource: "make_pitch_timeline", withExtension: "py") == nil)
    }
}
