import SwiftUI

/// Navegación de Labkia: Guiones, Progreso y Ajustes (las pantallas reales llegan con LBK-018, LBK-032 y LBK-028).
/// Con los argumentos de arranque `-designLock home|rehearsal|dashboard` y `-designVariant clima|escenario|respira`
/// muestra una pantalla de muestra para las capturas del design lock (docs/design-lock/shoot.sh).
struct RootView: View {
    private let theme = Theme.current
    private let designLockScreen = UserDefaults.standard.string(forKey: "designLock")

    var body: some View {
        Group {
            switch designLockScreen {
            case "home": HomeMock()
            case "rehearsal": RehearsalMock()
            case "dashboard": DashboardMock()
            default: tabs
            }
        }
        .environment(\.theme, theme)
        .tint(theme.cue)
    }

    private var tabs: some View {
        TabView {
            Tab(String(localized: "root.tab.scripts", table: "Root"), systemImage: "text.alignleft") {
                ContentUnavailableView(String(localized: "root.tab.scripts", table: "Root"), systemImage: "wind", description: Text("root.tagline", tableName: "Root"))
            }
            Tab(String(localized: "root.tab.progress", table: "Root"), systemImage: "chart.bar.xaxis") {
                DashboardMock()
            }
            Tab(String(localized: "root.tab.settings", table: "Root"), systemImage: "gearshape") {
                ContentUnavailableView(String(localized: "root.tab.settings", table: "Root"), systemImage: "gearshape")
            }
        }
    }
}

#Preview("Inicio · Clima") { HomeMock().environment(\.theme, .make(.clima)) }
#Preview("Ensayo · Escenario") { RehearsalMock().environment(\.theme, .make(.escenario)) }
#Preview("Tu progreso · Respira") { DashboardMock().environment(\.theme, .make(.respira)) }
