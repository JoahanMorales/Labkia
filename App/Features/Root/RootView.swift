import SwiftUI

/// Navegación de Labkia: Guiones, Progreso y Ajustes. Las pantallas reales llegan con LBK-018, LBK-032 y LBK-028;
/// mientras, Progreso y Ajustes muestran un marcador de posición.
/// Con el argumento de arranque `-designLock home|rehearsal|dashboard` muestra la pantalla de referencia de Escenario
/// para las capturas del design lock (docs/design-lock/shoot.sh).
struct RootView: View {
    private let theme = Theme.current
    private let designLockScreen = UserDefaults.standard.string(forKey: "designLock")

    var body: some View {
        Group {
            switch designLockScreen {
            case "home": HomeReference()
            case "rehearsal": RehearsalReference()
            case "dashboard": DashboardReference()
            default: tabs
            }
        }
        .environment(\.theme, theme)
        .tint(theme.cue)
    }

    private var tabs: some View {
        TabView {
            Tab(String(localized: "root.tab.scripts", table: "Root"), systemImage: "text.alignleft") {
                placeholder(String(localized: "root.tab.scripts", table: "Root"), "wind",
                            Text("root.tagline", tableName: "Root"))
            }
            Tab(String(localized: "root.tab.progress", table: "Root"), systemImage: "chart.bar.xaxis") {
                placeholder(String(localized: "root.tab.progress", table: "Root"), "chart.bar.xaxis", nil)
            }
            Tab(String(localized: "root.tab.settings", table: "Root"), systemImage: "gearshape") {
                placeholder(String(localized: "root.tab.settings", table: "Root"), "gearshape", nil)
            }
        }
    }

    private func placeholder(_ title: String, _ symbol: String, _ description: Text?) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: symbol)
        } description: {
            description
        }
        .foregroundStyle(theme.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.background.ignoresSafeArea())
    }
}

#Preview("Inicio") { HomeReference() }
#Preview("Ensayo") { RehearsalReference() }
#Preview("Tablero") { DashboardReference() }
#Preview("Pestañas") { RootView() }
