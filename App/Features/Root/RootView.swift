import SwiftUI

/// Navegación de Labkia: Guiones (LBK-018), Progreso (LBK-032) y Ajustes. Guiones y Progreso comparten una sola
/// biblioteca, así el tablero lee los mismos ensayos; «Practicar» abre el ensayo desde Progreso. Ajustes muestra un
/// marcador de posición hasta LBK-028.
/// Con el argumento de arranque `-designLock home|rehearsal|dashboard` muestra la pantalla de referencia de Escenario
/// para las capturas del design lock (docs/design-lock/shoot.sh).
struct RootView: View {
    private let theme = Theme.current
    private let designLockScreen = UserDefaults.standard.string(forKey: "designLock")
    @State private var library = ScriptLibrary.live()
    @State private var tab = RootTab.scripts
    /// Cambia al volver a Progreso o al cerrar un ensayo: el tablero se vuelve a crear y relee los hechos.
    @State private var progressToken = 0
    @State private var rehearsal: RehearsalLaunch?
    @State private var demoAfterRehearsal = false
    @State private var showDemo = false

    enum RootTab: Hashable { case scripts, progress, settings }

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
        TabView(selection: $tab) {
            Tab(String(localized: "root.tab.scripts", table: "Root"), systemImage: "theatermasks", value: RootTab.scripts) {
                ScriptsScreen(library: library)
            }
            Tab(String(localized: "root.tab.progress", table: "Root"), systemImage: "chart.bar.xaxis", value: RootTab.progress) {
                ProgressDashboardView(store: library.eventStore) { request in
                    rehearsal = RehearsalLaunch(request: request)
                }
                .id(progressToken)
            }
            Tab(String(localized: "root.tab.settings", table: "Root"), systemImage: "gearshape", value: RootTab.settings) {
                placeholder(String(localized: "root.tab.settings", table: "Root"), "gearshape", nil)
            }
        }
        .onChange(of: tab) { _, new in if new == .progress { progressToken += 1 } }
        .fullScreenCover(item: $rehearsal, onDismiss: {
            progressToken += 1
            if demoAfterRehearsal {
                demoAfterRehearsal = false
                showDemo = true
            }
        }) { launch in
            RehearsalView(request: launch.request, store: library.eventStore, onFinish: { _ in
                rehearsal = nil
                Task { await library.load() }
            }, onDemo: {
                // Micrófono negado: cierra el ensayo; la demostración se abre en su onDismiss.
                demoAfterRehearsal = true
                rehearsal = nil
            })
        }
        .fullScreenCover(isPresented: $showDemo) { DemoModeView() }
        #if DEBUG
        .task { await openFromLaunchArgument() }
        #endif
    }

    #if DEBUG
    /// Capturas: `-labkiaTab progress` abre Progreso; con `-labkiaSeed pitch -labkiaProgressSample YES` el store en
    /// memoria recibe cuatro ensayos de muestra (ProgressSampleData) antes de que el tablero lea.
    private func openFromLaunchArgument() async {
        let defaults = UserDefaults.standard
        if ScriptLibrarySeed.isRequested, defaults.bool(forKey: "labkiaProgressSample") {
            try? await ProgressSampleData.seed(into: library.eventStore)
            progressToken += 1
        }
        if defaults.string(forKey: "labkiaTab") == "progress" { tab = .progress }
    }
    #endif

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
