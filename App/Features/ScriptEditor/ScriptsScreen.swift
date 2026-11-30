import LabkiaCore
import SwiftUI

/// Pestaña Guiones (IDEA §4 paso 1, receta «Inicio» de DESIGN.md): la próxima presentación como boleto y la lista de
/// guiones con su fecha y su preparación. Vacío, cargando y error en español de México.
struct ScriptsScreen: View {
    @Environment(\.theme) private var theme
    @State private var library: ScriptLibrary
    @State private var path: [UUID] = []
    @State private var editor: EditorRequest?
    @State private var rehearsal: RehearsalLaunch?
    @State private var showDemo = false
    /// Micrófono negado en el ensayo: abrir la demostración en cuanto el ensayo termine de cerrarse.
    @State private var demoAfterRehearsal = false

    /// La biblioteca viene de afuera para que Guiones y Progreso lean el mismo store; sin ella, la de la app.
    init(library: ScriptLibrary? = nil) {
        _library = State(initialValue: library ?? ScriptLibrary.live())
    }

    var body: some View {
        NavigationStack(path: $path) {
            content
                .toolbarTitleDisplayMode(.inline)
                .toolbar {
                    if !library.items.isEmpty {
                        ToolbarItem(placement: .primaryAction) {
                            Button("Ver demostración", systemImage: "play.rectangle") { showDemo = true }
                        }
                        ToolbarItem(placement: .primaryAction) {
                            Button("Nuevo guion", systemImage: "plus") { editor = EditorRequest(existing: nil) }
                        }
                    }
                }
                .navigationDestination(for: UUID.self) { id in
                    ScriptDetailView(library: library, scriptID: id,
                                     onEdit: { item in editor = EditorRequest(existing: item) },
                                     onRehearse: { item in rehearse(item) })
                }
                .background(theme.background.ignoresSafeArea())
        }
        .sheet(item: $editor) { request in
            ScriptEditorView(library: library, existing: request.existing) { saved in
                editor = nil
                if path.last != saved.id { path = [saved.id] }
                Task { await library.prepareCues(for: saved) }
            }
        }
        .fullScreenCover(item: $rehearsal, onDismiss: {
            if demoAfterRehearsal {
                demoAfterRehearsal = false
                showDemo = true
            }
        }) { launch in
            rehearsalScreen(launch)
        }
        .fullScreenCover(isPresented: $showDemo) { DemoModeView() }
        .task {
            await library.load()
            openFromLaunchArgument()
        }
    }

    @ViewBuilder private var content: some View {
        if !library.loaded {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if library.loadFailed {
            ContentUnavailableView {
                Label("No pudimos abrir tus guiones", systemImage: "exclamationmark.triangle")
            } description: {
                Text("Tus datos siguen guardados en el teléfono. Intenta de nuevo.")
            } actions: {
                Button("Reintentar") { Task { await library.load() } }
            }
        } else if library.items.isEmpty {
            empty
        } else {
            list
        }
    }

    private var title: some View {
        Text("Guiones").font(theme.title()).foregroundStyle(theme.ink).accessibilityAddTraits(.isHeader)
    }

    private var empty: some View {
        VStack(spacing: 14) {
            title.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, -8)
            Spacer()
            Text("Pega el guion de tu presentación").font(theme.title(.title2)).foregroundStyle(theme.ink)
                .multilineTextAlignment(.center)
            Text("Labkia lo parte en oraciones y prepara las pistas que te sopla cuando te trabas.")
                .font(theme.body(.body)).foregroundStyle(theme.inkSoft).multilineTextAlignment(.center)
            PrimaryButton(title: "Nuevo guion") { editor = EditorRequest(existing: nil) }
                .padding(.top, 8)
            Button("Ver demostración") { showDemo = true }
                .font(theme.body(.headline)).foregroundStyle(theme.cue)
                .padding(.vertical, 8)
            Spacer()
        }
        .padding(.horizontal, 28)
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                title
                let next = library.nextPresentation(today: Date())
                if let next {
                    NavigationLink(value: next.id) { NextPresentationTicket(item: next) }
                        .buttonStyle(.plain)
                    PrimaryButton(title: "Ensayo general", systemImage: "theatermasks.fill") { rehearse(next, mode: .ensayoGeneral) }
                }
                let others = library.items.filter { $0.id != next?.id }
                if !others.isEmpty {
                    Text(next == nil ? "Tus guiones" : "Otros guiones").font(theme.title(.headline))
                        .foregroundStyle(theme.ink).padding(.top, 6)
                    ForEach(others) { item in
                        NavigationLink(value: item.id) { ScriptRow(item: item) }.buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 8)
        }
    }

    /// Abre el ensayo (LBK-019) de la versión actual del guion.
    private func rehearse(_ item: ScriptItem, mode: SessionMode = .ensayo) {
        rehearsal = RehearsalLaunch(request: RehearsalRequest(scriptID: item.id, version: item.version, mode: mode))
    }

    @ViewBuilder private func rehearsalScreen(_ launch: RehearsalLaunch) -> some View {
        #if DEBUG
        if let model = launch.preview {
            RehearsalView(model: model)
        } else {
            liveRehearsal(launch)
        }
        #else
        liveRehearsal(launch)
        #endif
    }

    private func liveRehearsal(_ launch: RehearsalLaunch) -> some View {
        RehearsalView(request: launch.request, store: library.eventStore, onFinish: { _ in
            // El resumen (LBK-021) se abrirá aquí con la sesión; mientras, vuelve al guion con su preparación al día.
            rehearsal = nil
            Task { await library.load() }
        }, onDemo: {
            // Micrófono negado: cierra el ensayo; la demostración (LBK-020) se abre en su onDismiss.
            demoAfterRehearsal = true
            rehearsal = nil
        })
    }

    /// Capturas: `-labkiaScreen editor|detail` abre el editor vacío o el primer guion (solo Debug).
    private func openFromLaunchArgument() {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "labkiaScreen") {
        case "editor": editor = EditorRequest(existing: nil)
        case "edit": if let first = library.items.first { editor = EditorRequest(existing: first) }
        case "detail": if let first = library.items.first { path = [first.id] }
        default: break
        }
        if let state = UserDefaults.standard.string(forKey: "labkiaRehearsal"), let item = library.items.first {
            rehearsal = RehearsalLaunch.preview(state, item: item)
        }
        #endif
    }
}

struct EditorRequest: Identifiable {
    let id = UUID()
    let existing: ScriptItem?
}

/// El boleto de la próxima presentación: días que faltan, fecha, último ensayo, ensayos y preparación.
private struct NextPresentationTicket: View {
    @Environment(\.theme) private var theme
    let item: ScriptItem

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Label("TU PRÓXIMA FUNCIÓN", systemImage: "ticket.fill")
                    .font(theme.body(.caption).weight(.semibold)).tracking(0.6).foregroundStyle(theme.cue)
                Text(item.script.title).font(theme.title(.title2)).foregroundStyle(theme.ink).lineLimit(2)
                countdown
                if let date = item.script.presentationDate {
                    Text(ScriptFormat.longDate(date).capitalizedFirst).font(theme.body(.subheadline))
                        .foregroundStyle(theme.inkSoft)
                }
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(TicketHalf(top: true).fill(theme.surface))
            DashedLine().stroke(theme.line, style: StrokeStyle(lineWidth: 1.5, dash: [5, 6])).frame(height: 1)
                .padding(.horizontal, 22)
                .background(theme.surface.padding(.horizontal, 14))
            HStack {
                stat(item.lastDuration.map(ScriptFormat.duration) ?? "—", "último ensayo")
                stat("\(item.sessionCount)", item.sessionCount == 1 ? "ensayo" : "ensayos")
                stat(item.readiness.map { "\(Int(($0 * 100).rounded()))%" } ?? "—", "listo")
            }
            .padding(.horizontal, 22).padding(.vertical, 18)
            .background(TicketHalf(top: false).fill(theme.surface))
        }
        .compositingGroup()
        .shadow(color: theme.shadow, radius: 16, y: 8)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Abre el guion")
    }

    @ViewBuilder private var countdown: some View {
        let days = item.script.presentationDate.map { ScriptFormat.daysUntil($0, from: Date()) } ?? 0
        if days == 0 {
            Text("Hoy es tu presentación").font(theme.title(.title)).foregroundStyle(theme.ink).padding(.vertical, 8)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("\(days)").font(.system(size: 88, weight: .bold, design: .rounded)).foregroundStyle(theme.ink)
                    .minimumScaleFactor(0.5).lineLimit(1)
                Text(days == 1 ? "día para subir\nal escenario" : "días para subir\nal escenario")
                    .font(theme.body(.title3)).foregroundStyle(theme.inkSoft)
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(theme.title(.title2).monospacedDigit()).foregroundStyle(theme.ink)
            Text(label).font(theme.body(.caption)).foregroundStyle(theme.inkSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Una fila de la lista: título, fecha y preparación.
private struct ScriptRow: View {
    @Environment(\.theme) private var theme
    let item: ScriptItem

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.script.title).font(theme.body(.body).weight(.semibold)).foregroundStyle(theme.ink)
                    .lineLimit(1)
                Text(detail).font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(theme.inkSoft)
                .accessibilityHidden(true)
        }
        .padding(16)
        .background(theme.surface, in: .rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        let date = item.script.presentationDate.map(ScriptFormat.shortDate) ?? "Sin fecha"
        let ready = item.readiness.map { "\(Int(($0 * 100).rounded()))% listo" } ?? "Sin ensayos"
        return "\(item.version.segments.count) oraciones · \(date) · \(ready)"
    }
}

/// Fechas y duraciones en español de México, igual en toda la pantalla.
enum ScriptFormat {
    static let locale = Locale(identifier: "es_MX")

    static func longDate(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(locale))
    }

    static func shortDate(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated).locale(locale))
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    static func daysUntil(_ date: Date, from today: Date) -> Int {
        let calendar = Calendar.current
        return max(0, calendar.dateComponents([.day], from: calendar.startOfDay(for: today),
                                              to: calendar.startOfDay(for: date)).day ?? 0)
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

/// Un ensayo por abrir. En Debug puede traer un estado fijo para capturas (`-labkiaRehearsal primer|corta|…`).
struct RehearsalLaunch: Identifiable {
    let id = UUID()
    let request: RehearsalRequest
    #if DEBUG
    var preview: RehearsalModel? = nil

    @MainActor
    static func preview(_ state: String, item: ScriptItem) -> RehearsalLaunch? {
        let request = RehearsalRequest(scriptID: item.id, version: item.version)
        let segments = item.version.segments
        guard segments.count > 6 else { return nil }
        let segment = segments[6]
        func cue(_ level: CueLevel, _ count: Int) -> Cue {
            Cue(segmentStableID: segment.stableID, segmentIndex: 6, startWord: 10, wordCount: count, level: level,
                text: segment.text.split(separator: " ").dropFirst(10).prefix(count).joined(separator: " "))
        }
        let model: RehearsalModel? = switch state {
        case "primer": .preview(.primer, request: request)
        case "calibrating": .preview(.calibrating, request: request, elapsed: 1)
        case "corta": .preview(.rehearsing, request: request, cue: cue(.corta, 2), segment: 6, word: 10, elapsed: 63)
        default: nil
        }
        return model.map { RehearsalLaunch(request: request, preview: $0) }
    }
    #endif
}
