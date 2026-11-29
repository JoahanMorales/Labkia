import Foundation

/// Datos de muestra para capturas y pruebas manuales: con el argumento de arranque `-labkiaSeed pitch` la app abre un
/// store en memoria con el pitch de Labkia (Fixtures/scripts) y fecha de presentación en 5 días. Solo en Debug: en
/// Release `isRequested` siempre es falso y nunca se toca el store real.
enum ScriptLibrarySeed {
    static var isRequested: Bool {
        #if DEBUG
        UserDefaults.standard.string(forKey: "labkiaSeed") == "pitch"
        #else
        false
        #endif
    }

    @MainActor
    static func seed(into library: ScriptLibrary) async {
        guard let url = Bundle.main.url(forResource: "pitch-labkia", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return }
        let date = Calendar.current.date(byAdding: .day, value: 5, to: Date())
        _ = try? await library.save(title: "Pitch de Labkia", text: text, presentationDate: date, editing: nil)
    }
}
