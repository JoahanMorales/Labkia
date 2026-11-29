import SwiftUI

/// Entrada de la app. Toda la lógica vive en `LabkiaCore`; la app es una capa delgada (IDEA §5.1).
@main
struct LabkiaApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}
