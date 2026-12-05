import AVFoundation
import LabkiaCore
import SwiftUI

/// Navegación de Labkia: Guiones (LBK-018), Progreso (LBK-032) y Ajustes. Guiones y Progreso comparten una sola
/// biblioteca, así el tablero lee los mismos ensayos; «Practicar» abre el ensayo desde Progreso. Ajustes muestra un
/// marcador de posición hasta LBK-028.
/// Con el argumento de arranque `-designLock home|rehearsal|dashboard` muestra la pantalla de referencia de Escenario
/// para las capturas del design lock (docs/design-lock/shoot.sh).
struct RootView: View {
    private let theme = Theme.current
    private let designLockScreen = UserDefaults.standard.string(forKey: "designLock")
    @State private var library = RootView.makeLibrary()
    @State private var tab = RootTab.scripts
    /// Cambia al volver a Progreso o al cerrar un ensayo: el tablero se vuelve a crear y relee los hechos.
    @State private var progressToken = 0
    @State private var rehearsal: RehearsalLaunch?
    @State private var demoAfterRehearsal = false
    @State private var showDemo = false
    #if DEBUG
    /// Capturas: el fin de ensayo con la muestra (`-labkiaSummary seeded`) o el aviso «LO QUE SIGUE» (`-labkiaRehearsal previo`).
    @State private var debugCover: DebugCover?
    #endif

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
                SettingsView(store: library.eventStore)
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
        .overlay(alignment: tab == .scripts ? .topLeading : .topTrailing) {
            // En Guiones a la izquierda: a la derecha están los botones de la barra.
            if Self.wantsSample {
                Label("Datos de muestra", systemImage: "play.rectangle")
                    .font(theme.body(.footnote).weight(.semibold)).foregroundStyle(theme.cue)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(theme.cueGlow, in: .capsule)
                    .padding(.horizontal, 20).padding(.top, tab == .scripts ? 10 : 50)
                    .accessibilityLabel("Datos de muestra: ensayos de ejemplo, no los tuyos")
            }
        }
        .task { await openFromLaunchArgument() }
        .fullScreenCover(item: $debugCover) { cover in
            switch cover {
            case .summary:
                AfterRehearsalView(model: SummarySeed.afterModel(), onRehearseHard: { _ in }, onDone: { debugCover = nil })
            case .preview(let model):
                RehearsalView(model: model)
            }
        }
        #endif
    }

    /// La biblioteca de la app; en Debug, con `-labkiaProgressSample YES`, una en memoria con ensayos de muestra.
    private static func makeLibrary() -> ScriptLibrary {
        #if DEBUG
        if wantsSample {
            return ScriptLibrary(store: InMemoryEventStore(),
                                 speaker: SynthesizedCueSpeaker(engine: AVAudioEngine(),
                                                                directory: LabkiaStorage.cueAudioDirectory))
        }
        #endif
        return ScriptLibrary.live()
    }

    #if DEBUG
    private static var wantsSample: Bool { UserDefaults.standard.bool(forKey: "labkiaProgressSample") }

    /// Capturas: `-labkiaProgressSample YES` llena un store en memoria con el pitch y cuatro ensayos (Guiones y
    /// Progreso leen lo mismo); `-labkiaTab progress` abre Progreso; `-labkiaProgressPractice YES` abre el ensayo del
    /// primer punto de traba, como el botón «Practicar».
    private func openFromLaunchArgument() async {
        let defaults = UserDefaults.standard
        if Self.wantsSample {
            try? await ProgressSampleData.seed(into: library.eventStore)
            await library.load()
            progressToken += 1
        }
        if defaults.string(forKey: "labkiaTab") == "progress" { tab = .progress }
        if defaults.string(forKey: "labkiaTab") == "settings" { tab = .settings }
        if SummaryDebugScreen.requested == "seeded" { debugCover = .summary }
        if defaults.string(forKey: "labkiaRehearsal") == "previo" {
            await library.load()
            if let item = library.items.first, item.version.segments.count > 6 {
                let segment = item.version.segments[6]
                let words = segment.text.split(separator: " ").dropFirst(10).prefix(2).joined(separator: " ")
                let cue = Cue(segmentStableID: segment.stableID, segmentIndex: 6, startWord: 10, wordCount: 2, level: .corta,
                              text: words)
                debugCover = .preview(.preview(.rehearsing, request: RehearsalRequest(scriptID: item.id, version: item.version),
                                               previewCue: cue, segment: 6, word: 10, elapsed: 63))
            }
        }
        if defaults.bool(forKey: "labkiaProgressPractice") {
            let model = ProgressModel(store: library.eventStore)
            await model.load()
            if let spot = model.report.insights.troubleSpots.first,
               let segment = model.segmentIndex(of: spot.segmentStableID),
               let request = model.practiceRequest(for: WordRef(segmentIndex: segment, wordIndex: spot.wordIndex)) {
                try? await Task.sleep(for: .seconds(1))
                rehearsal = RehearsalLaunch(request: request)
            }
        }
    }
    #endif

    #if DEBUG
    enum DebugCover: Identifiable {
        case summary
        case preview(RehearsalModel)

        var id: String {
            switch self {
            case .summary: "summary"
            case .preview: "preview"
            }
        }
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
