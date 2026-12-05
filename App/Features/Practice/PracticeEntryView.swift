import LabkiaCore
import SwiftUI

/// «Practicar» (paso 6, receta flow de DESIGN.md, sin relleno de IA como el tablero). Hero: el calentamiento del día
/// con los puntos que incluye. Debajo: el plan de hoy si el guion tiene fecha y «Solo mis trabas», cada momento con
/// «Ensayar este momento». Cada botón abre un ensayo solo con esos tramos (`PracticeLaunch`).
struct PracticeEntryView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented
    @State private var model: PracticeModel
    let onRehearse: (RehearsalRequest) -> Void

    init(store: any EventStore, scriptID: UUID? = nil, onRehearse: @escaping (RehearsalRequest) -> Void) {
        _model = State(initialValue: PracticeModel(store: store, scriptID: scriptID))
        self.onRehearse = onRehearse
    }

    #if DEBUG
    init(model: PracticeModel, onRehearse: @escaping (RehearsalRequest) -> Void = { _ in }) {
        _model = State(initialValue: model)
        self.onRehearse = onRehearse
    }
    #endif

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    content
                }
                .padding(.horizontal, 20).padding(.vertical, 8)
            }
            .task {
                await model.load()
                #if DEBUG
                // Capturas: `-labkiaPracticeScroll hard` baja a «Solo mis trabas».
                if let anchor = UserDefaults.standard.string(forKey: "labkiaPracticeScroll") {
                    try? await Task.sleep(for: .milliseconds(400))
                    proxy.scrollTo(anchor, anchor: .top)
                }
                #endif
            }
        }
        .background(theme.background.ignoresSafeArea())
        .refreshable { await model.load() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text("Practicar").font(theme.title()).foregroundStyle(theme.ink).accessibilityAddTraits(.isHeader)
                Spacer()
                // Abierta como hoja (desde Progreso): un botón para cerrarla, además del gesto de bajar (LBK-067).
                if isPresented {
                    Button("Cerrar") { dismiss() }
                        .font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.cue)
                        .frame(minWidth: 44, minHeight: 44)
                }
            }
            if let script = model.script {
                Text(subtitle(script)).font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
            }
        }
    }

    private func subtitle(_ script: Script) -> String {
        guard let days = model.daysLeft, days >= 0 else { return script.title }
        let when = switch days {
        case 0: "presentas hoy"
        case 1: "presentas mañana"
        default: "faltan \(days) días"
        }
        return "\(script.title) · \(when)"
    }

    @ViewBuilder private var content: some View {
        if !model.loaded {
            ProgressView().frame(maxWidth: .infinity).padding(.top, 60)
        } else if model.failed {
            LabkiaCard {
                Text("No se pudo armar tu práctica.").font(theme.body(.headline)).foregroundStyle(theme.ink)
                QuietButton(title: "Reintentar", systemImage: "arrow.clockwise") { Task { await model.load() } }
            }
        } else if model.script == nil || !model.hasData {
            empty
        } else {
            if let warmup = model.warmup { warmupCard(warmup) }
            if let today = model.today { todayCard(today) }
            if let hard = model.hard { hardSection(hard) }
        }
    }

    private var empty: some View {
        LabkiaCard {
            Text("Sin práctica todavía").font(theme.body(.headline)).foregroundStyle(theme.ink)
            Text(model.script == nil
                 ? "Escribe un guion en Guiones y ensáyalo completo una vez."
                 : "Ensaya el guion completo una vez: con eso armo tu calentamiento y tus puntos difíciles.")
                .font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
        }
    }

    // MARK: Hero: calentamiento del día (cada momento crítico con «Practicar»)

    private func warmupCard(_ plan: PracticePlan) -> some View {
        LabkiaCard {
            Text("Calentamiento del día").font(theme.title(.title2)).foregroundStyle(theme.ink)
                .accessibilityAddTraits(.isHeader)
            if plan.items.isEmpty {
                Text(plan.reason).font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
            } else {
                Text("Tus \(plan.items.count == 1 ? "un punto" : "\(plan.items.count) puntos") de traba, del peor al más leve · unos 5 minutos")
                    .font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(plan.items.enumerated()), id: \.offset) { n, item in
                        momentRow(n + 1, item)
                    }
                }
                if let request = model.request(for: plan) {
                    PrimaryButton(title: "Empezar calentamiento", systemImage: "play.fill") { onRehearse(request) }
                        .padding(.top, 4)
                }
            }
        }
    }

    private func momentRow(_ n: Int, _ item: PracticeItem) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Text("\(n)").font(theme.body(.footnote).weight(.bold)).foregroundStyle(theme.surface)
                .frame(width: 22, height: 22).background(Circle().fill(theme.heatStuckInk))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("«\(model.excerpt(item))»").font(theme.body(.body).weight(.semibold)).foregroundStyle(theme.ink)
                Text("Oración \(item.segmentIndex + 1)").font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 8)
            if let request = model.request(for: item) {
                Button("Practicar") { onRehearse(request) }
                    .font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.cue)
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .background(theme.cueGlow, in: .capsule)
                    .accessibilityLabel("Practicar «\(model.excerpt(item))», oración \(item.segmentIndex + 1)")
            }
        }
    }

    // MARK: Plan de hoy (con fecha)

    private func todayCard(_ plan: PracticePlan) -> some View {
        LabkiaCard {
            Text("Plan de hoy").font(theme.body(.headline)).foregroundStyle(theme.ink).accessibilityAddTraits(.isHeader)
            Text(plan.reason).font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
            if !plan.items.isEmpty, let request = model.request(for: plan) {
                QuietButton(title: plan.kind == .ensayoGeneral ? "Ensayo general" : "Repasar estos puntos",
                            systemImage: "calendar") { onRehearse(request) }
            }
        }
    }

    // MARK: Lo difícil del último ensayo

    /// Solo si el último ensayo completo tuvo oraciones que se trabaron (si no, el calentamiento ya cubre todo).
    @ViewBuilder private func hardSection(_ plan: PracticePlan) -> some View {
        if !plan.items.isEmpty {
            LabkiaCard {
                Text("Lo difícil del último ensayo").font(theme.body(.headline)).foregroundStyle(theme.ink)
                    .accessibilityAddTraits(.isHeader).id("hard")
                Text("\(plan.items.count == 1 ? "Una oración se trabó" : "\(plan.items.count) oraciones se trabaron"): las ensayas solas, cada una con la anterior.")
                    .font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
                Text(plan.items.map { "Oración \($0.segmentIndex + 1)" }.joined(separator: " · "))
                    .font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
                if let request = model.request(for: plan) {
                    QuietButton(title: "Ensayar lo difícil", systemImage: "play") { onRehearse(request) }
                }
            }
        }
    }
}
