import Charts
import LabkiaCore
import SwiftUI

/// «Tu progreso» (receta dashboard de DESIGN.md; el tablero va sin relleno de IA). Hero: el guion como mapa de calor
/// por palabra; tocar una palabra muestra su historia y «Practicar este punto». Debajo: dónde te trabas, patrones,
/// tendencia por ensayo y por sección, muletillas y preparación. Sin ensayos, una invitación y nunca gráficas vacías.
struct ProgressDashboardView: View {
    @Environment(\.theme) private var theme
    @State private var model: ProgressModel
    @State private var selectedWord: WordRef?
    @State private var showAllSentences = false
    @State private var showPractice = false
    /// El ensayo que pidió la pantalla de práctica: se abre cuando la hoja termina de cerrarse.
    @State private var pendingPractice: RehearsalRequest?
    private let store: any EventStore
    /// Abrir un ensayo (de un punto, o el primero).
    let onRehearse: (RehearsalRequest) -> Void

    init(store: any EventStore, onRehearse: @escaping (RehearsalRequest) -> Void) {
        _model = State(initialValue: ProgressModel(store: store))
        self.store = store
        self.onRehearse = onRehearse
    }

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
                try? await Task.sleep(for: .milliseconds(400))
                openFromLaunchArgument(proxy)
                #endif
            }
        }
        .background(theme.background.ignoresSafeArea())
        .refreshable { await model.load() }
        .sheet(item: $selectedWord) { word in
            WordHistorySheet(model: model, word: word) { request in
                selectedWord = nil
                onRehearse(request)
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showPractice, onDismiss: {
            if let request = pendingPractice {
                pendingPractice = nil
                onRehearse(request)
            }
        }) {
            PracticeEntryView(store: store, scriptID: model.selectedID) { request in
                pendingPractice = request
                showPractice = false
            }
            .presentationDragIndicator(.visible)
        }
    }

    // MARK: Encabezado

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text("Tu progreso").font(theme.title()).foregroundStyle(theme.ink).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                if model.hasData {
                    Button("Practicar") { showPractice = true }
                        .font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.cue)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(theme.cueGlow, in: .capsule)
                        .accessibilityHint("Abre tu práctica de hoy")
                }
            }
            if let selected = model.selected {
                if model.scripts.count > 1 {
                    Menu {
                        ForEach(model.scripts) { item in
                            Button(item.script.title) { Task { await model.select(item.id) } }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(subtitle(selected))
                            Image(systemName: "chevron.down").font(.caption.weight(.semibold))
                        }
                        .font(theme.body(.subheadline)).foregroundStyle(theme.cue)
                    }
                    .accessibilityLabel("Guion: \(selected.script.title). Cambiar de guion")
                } else {
                    Text(subtitle(selected)).font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
                }
            }
        }
    }

    private func subtitle(_ item: ProgressScript) -> String {
        let count = model.sessions.count
        let rehearsals = count == 1 ? "1 ensayo" : "\(count) ensayos"
        return "\(item.script.title) · \(rehearsals)"
    }

    // MARK: Contenido

    @ViewBuilder private var content: some View {
        if !model.loaded {
            ProgressView().frame(maxWidth: .infinity).padding(.top, 60)
        } else if model.failed {
            emptyCard("No pudimos leer tus ensayos", "Tus datos siguen guardados en el teléfono. Desliza hacia abajo para intentar de nuevo.", action: nil)
        } else if model.scripts.isEmpty {
            emptyCard("Aún no tienes guiones", "Pega uno en Guiones y ensáyalo: aquí verás dónde te trabas y cómo mejoras.", action: nil)
        } else if !model.hasData, let selected = model.selected {
            emptyCard("Aún no ensayas «\(selected.script.title)»",
                      "Cuando ensayes, aquí verás en qué palabras te trabas, si mejoras y qué tan listo vas para tu presentación.",
                      action: ("Ensayar", RehearsalRequest(scriptID: selected.id, version: selected.version)))
        } else {
            readiness
            heatMap
            spots
            patterns
            trend
            practiceCall
        }
    }

    /// El tablero termina en una acción (DESIGN.md): la práctica del día de este guion.
    private var practiceCall: some View {
        PrimaryButton(title: "Calentamiento del día", systemImage: "play.fill") { showPractice = true }
            .padding(.top, 8)
            .accessibilityHint("Abre tu práctica de hoy: calentamiento, plan y lo difícil")
    }

    private func emptyCard(_ title: String, _ detail: String, action: (String, RehearsalRequest)?) -> some View {
        LabkiaCard {
            Text(title).font(theme.title(.title3)).foregroundStyle(theme.ink)
            Text(detail).font(theme.body(.body)).foregroundStyle(theme.inkSoft)
            if let action {
                PrimaryButton(title: action.0) { onRehearse(action.1) }.padding(.top, 4)
            }
        }
        .padding(.top, 8)
    }

    // MARK: Preparación

    @ViewBuilder private var readiness: some View {
        HStack(spacing: 10) {
            if let readiness = model.report.insights.readiness {
                tile("\(Int((readiness.masteredFraction * 100).rounded()))%", "oraciones dominadas",
                     readiness.daysToPresentation.map { $0 == 0 ? "tu presentación es hoy" : $0 == 1 ? "falta 1 día" : "faltan \($0) días" })
                tile("\(readiness.openSpots)", readiness.openSpots == 1 ? "punto abierto" : "puntos abiertos",
                     readiness.lastGeneralRehearsal.map { "general: \(ProgressFormat.shortDate($0))" } ?? "sin ensayo general")
            }
            if let fillers = model.report.fillersPerMinute {
                tile(String(format: "%.1f", fillers), "muletillas/min", nil)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func tile(_ value: String, _ label: String, _ note: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(theme.title(.title).monospacedDigit()).foregroundStyle(theme.ink)
                .minimumScaleFactor(0.6).lineLimit(1)
            Text(label).font(theme.body(.caption)).foregroundStyle(theme.inkSoft)
            if let note { Text(note).font(theme.body(.caption2)).foregroundStyle(theme.inkSoft) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(14).background(theme.surface, in: .rect(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }

    // MARK: Hero: el guion como mapa de calor

    private var heatMap: some View {
        LabkiaCard {
            Text("Tu guion, palabra por palabra").font(theme.title(.headline)).foregroundStyle(theme.ink)
            Text("Toca una palabra marcada para ver su historia.").font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
            HStack(spacing: 14) {
                legend(nil, "Sin trabas")
                legend(theme.heatAlmost, "1 traba")
                legend(theme.heatStuckInk, "2 o más")
            }
            VStack(alignment: .leading, spacing: 12) {
                ForEach(visibleSegments, id: \.index) { segment in
                    if segment.isSectionStart, segment.index > 0 {
                        Rectangle().fill(theme.line).frame(height: 1)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(segment.index + 1)").font(theme.body(.caption).monospacedDigit().weight(.semibold))
                            .foregroundStyle(theme.inkSoft).frame(minWidth: 20, alignment: .trailing)
                            .accessibilityHidden(true)
                        FlowLayout(spacing: 4, lineSpacing: 6) {
                            ForEach(Array(ProgressModel.tokens(segment.text).enumerated()), id: \.offset) { index, token in
                                word(token, WordRef(segmentIndex: segment.index, wordIndex: index))
                            }
                        }
                    }
                }
            }
            .padding(.top, 4)
            if visibleSegments.count < model.segments.count || showAllSentences {
                Button(showAllSentences ? "Ver solo donde te trabas" : "Ver las \(model.segments.count) oraciones") {
                    withAnimation { showAllSentences.toggle() }
                }
                .font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.cue)
                .padding(.top, 4)
            }
        }
    }

    /// Por defecto, solo las oraciones donde hubo trabas (el guion completo a un toque).
    private var visibleSegments: [Segment] {
        guard !showAllSentences else { return model.segments }
        let marked = model.segments.filter { segment in
            ProgressModel.tokens(segment.text).indices.contains { model.heat(WordRef(segmentIndex: segment.index, wordIndex: $0)) > 0 }
        }
        return marked.isEmpty ? model.segments : marked
    }

    #if DEBUG
    /// Capturas: `-labkiaProgressWord 6,10` abre la historia de esa palabra; `-labkiaProgressScroll spots|trend` baja;
    /// `-labkiaOpenPractice YES` abre la hoja de práctica.
    private func openFromLaunchArgument(_ proxy: ScrollViewProxy) {
        if let raw = UserDefaults.standard.string(forKey: "labkiaProgressWord") {
            let parts = raw.split(separator: ",").compactMap { Int($0) }
            if parts.count == 2 { selectedWord = WordRef(segmentIndex: parts[0], wordIndex: parts[1]) }
        }
        if let anchor = UserDefaults.standard.string(forKey: "labkiaProgressScroll") {
            proxy.scrollTo(anchor, anchor: .top)
        }
        if UserDefaults.standard.bool(forKey: "labkiaOpenPractice") { showPractice = true }
    }
    #endif

    @ViewBuilder private func word(_ token: String, _ ref: WordRef) -> some View {
        let cues = model.heat(ref)
        if cues == 0 {
            Text(token).font(theme.body(.body)).foregroundStyle(theme.ink)
                .accessibilityHidden(true)
        } else {
            Button { selectedWord = ref } label: {
                Text(token)
                    .font(theme.body(.body).weight(cues >= 2 ? .bold : .semibold))
                    .foregroundStyle(cues >= 2 ? theme.heatStuckInk : theme.ink)
                    .underline(cues == 1, pattern: .dot, color: theme.heatAlmost)
                    .padding(.horizontal, cues >= 2 ? 3 : 0)
                    .background(cues >= 2 ? theme.heatStuck : .clear, in: .rect(cornerRadius: 4))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(token): \(cues == 1 ? "1 traba" : "\(cues) trabas"). Oración \(ref.segmentIndex + 1)")
            .accessibilityHint("Abre su historia")
        }
    }

    private func legend(_ color: Color?, _ title: String) -> some View {
        HStack(spacing: 5) {
            if let color {
                RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 10, height: 10)
            } else {
                RoundedRectangle(cornerRadius: 2).strokeBorder(theme.line, lineWidth: 1.5).frame(width: 10, height: 10)
            }
            Text(title).font(theme.body(.caption)).foregroundStyle(theme.inkSoft)
        }
    }

    // MARK: Dónde te trabas

    @ViewBuilder private var spots: some View {
        let top = Array(model.report.insights.troubleSpots.prefix(3))
        if !top.isEmpty {
            Text("Dónde te trabas").font(theme.title(.title3)).foregroundStyle(theme.ink).padding(.top, 4)
                .id("spots")
            ForEach(Array(top.enumerated()), id: \.offset) { n, spot in
                if let segment = model.segmentIndex(of: spot.segmentStableID) {
                    spotCard(n + 1, spot, WordRef(segmentIndex: segment, wordIndex: spot.wordIndex))
                }
            }
        }
    }

    private func spotCard(_ n: Int, _ spot: TroubleSpot, _ ref: WordRef) -> some View {
        let improving = model.improvesWithoutHelp(ref)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text("\(n)").font(theme.body(.footnote).weight(.bold)).foregroundStyle(theme.surface)
                    .frame(width: 22, height: 22).background(Circle().fill(theme.heatStuckInk))
                Text("Oración \(ref.segmentIndex + 1)").font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
            }
            Text("«\(model.words(segment: ref.segmentIndex, from: ref.wordIndex, count: 3))»")
                .font(theme.title(.title3)).foregroundStyle(theme.ink)
            Text(spotDetail(spot, improving: improving)).font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
            HStack(spacing: 10) {
                if let request = model.practiceRequest(for: ref) {
                    Button("Practicar") { onRehearse(request) }
                        .font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.cue)
                        .padding(.horizontal, 16).padding(.vertical, 8)
                        .background(theme.cueGlow, in: .capsule)
                }
                Button("Ver historia") { selectedWord = ref }
                    .font(theme.body(.subheadline)).foregroundStyle(theme.cue)
            }
            .padding(.top, 2)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface, in: .rect(cornerRadius: theme.cornerRadius))
    }

    private func spotDetail(_ spot: TroubleSpot, improving: Bool) -> String {
        let level = switch spot.typicalLevel {
        case .corta: "pista corta"
        case .media: "pista media"
        case .larga: "pista larga"
        }
        var parts = ["sueles necesitar la \(level)"]
        if let seconds = spot.typicalSecondsToResume { parts.append(String(format: "retomas en %.1f s", seconds)) }
        if improving { parts.append("en el último ensayo ya no la necesitaste") }
        return parts.joined(separator: " · ").capitalizedFirstLetter
    }

    // MARK: Patrones

    @ViewBuilder private var patterns: some View {
        if !model.report.insights.patterns.isEmpty {
            LabkiaCard {
                Text("Patrones").font(theme.title(.headline)).foregroundStyle(theme.ink)
                ForEach(Array(model.report.insights.patterns.enumerated()), id: \.offset) { _, pattern in
                    Text(pattern.message).font(theme.body(.body)).foregroundStyle(theme.ink)
                }
            }
        }
    }

    // MARK: Tendencia

    private var trend: some View {
        let points = Array(model.report.insights.trend.enumerated())
        let sections = model.sectionTotals
        return LabkiaCard {
            Text("Trabas por ensayo").font(theme.title(.headline)).foregroundStyle(theme.ink)
                .id("trend")
            Chart(points, id: \.offset) { n, point in
                BarMark(x: .value("Ensayo", "\(n + 1)"), y: .value("Trabas", point.cueCount))
                    .foregroundStyle(theme.cue)
                    .cornerRadius(4)
            }
            .chartYAxis { AxisMarks(position: .leading) }
            .frame(height: 140)
            .accessibilityChartDescriptor(TrendDescriptor(values: points.map { ("Ensayo \($0.offset + 1)", $0.element.cueCount) },
                                                          title: "Trabas por ensayo", axis: "Ensayo"))
            if sections.count > 1 {
                Text("Por sección, últimos ensayos").font(theme.body(.subheadline).weight(.semibold))
                    .foregroundStyle(theme.ink).padding(.top, 8)
                Chart(sections, id: \.section) { item in
                    BarMark(x: .value("Sección", "\(item.section + 1)"), y: .value("Trabas", item.cues))
                        .foregroundStyle(item.cues == sections.map(\.cues).max() && item.cues > 0 ? theme.heatStuckInk : theme.heatFluent)
                        .cornerRadius(4)
                }
                .chartYAxis { AxisMarks(position: .leading) }
                .frame(height: 120)
                .accessibilityChartDescriptor(TrendDescriptor(values: sections.map { ("Sección \($0.section + 1)", $0.cues) },
                                                              title: "Trabas por sección", axis: "Sección"))
            }
        }
    }
}

/// La historia de una palabra: trabas por ensayo, escalón, si mejora sin ayuda y «Practicar este punto».
private struct WordHistorySheet: View {
    @Environment(\.theme) private var theme
    let model: ProgressModel
    let word: WordRef
    let onPractice: (RehearsalRequest) -> Void

    var body: some View {
        let history = model.history(word)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Oración \(word.segmentIndex + 1)").font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
                Text("«\(model.words(segment: word.segmentIndex, from: word.wordIndex, count: 3))»")
                    .font(theme.title(.title2)).foregroundStyle(theme.ink)
                if model.improvesWithoutHelp(word) {
                    Label("En el último ensayo ya no necesitaste pista aquí", systemImage: "checkmark.circle.fill")
                        .font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.cue)
                }
                Chart(history) { stat in
                    BarMark(x: .value("Ensayo", "\(stat.number)"), y: .value("Pistas", stat.cues))
                        .foregroundStyle(stat.cues >= 2 ? theme.heatStuckInk : stat.cues == 1 ? theme.heatAlmost : theme.heatFluent)
                        .cornerRadius(4)
                }
                .chartYAxis { AxisMarks(position: .leading) }
                .frame(height: 120)
                .accessibilityChartDescriptor(TrendDescriptor(values: history.map { ("Ensayo \($0.number)", $0.cues) },
                                                              title: "Pistas en esta palabra por ensayo", axis: "Ensayo"))
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(history) { stat in
                        HStack {
                            Text("Ensayo \(stat.number) · \(ProgressFormat.shortDate(stat.date))")
                                .font(theme.body(.subheadline)).foregroundStyle(theme.ink)
                            Spacer()
                            Text(detail(stat)).font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                if let request = model.practiceRequest(for: word) {
                    PrimaryButton(title: "Practicar este punto") { onPractice(request) }.padding(.top, 6)
                }
            }
            .padding(20)
        }
        .background(theme.background.ignoresSafeArea())
    }

    private func detail(_ stat: WordSessionStat) -> String {
        guard stat.cues > 0, let level = stat.maxLevel else { return "sin pista" }
        let name = switch level {
        case .corta: "corta"
        case .media: "media"
        case .larga: "larga"
        }
        return stat.cues == 1 ? "1 pista · \(name)" : "\(stat.cues) pistas · hasta \(name)"
    }
}

/// Descripción de una gráfica de barras para VoiceOver y la gráfica de audio.
private struct TrendDescriptor: AXChartDescriptorRepresentable {
    let values: [(String, Int)]
    let title: String
    let axis: String

    func makeChartDescriptor() -> AXChartDescriptor {
        let maxValue = Double(values.map(\.1).max() ?? 0)
        let x = AXCategoricalDataAxisDescriptor(title: axis, categoryOrder: values.map(\.0))
        let y = AXNumericDataAxisDescriptor(title: "Trabas", range: 0...max(maxValue, 1), gridlinePositions: []) {
            "\(Int($0)) trabas"
        }
        let series = AXDataSeriesDescriptor(name: title, isContinuous: false,
                                            dataPoints: values.map { AXDataPoint(x: $0.0, y: Double($0.1)) })
        return AXChartDescriptor(title: title, summary: nil, xAxis: x, yAxis: y, additionalAxes: [], series: [series])
    }
}

/// Acomoda palabras en renglones, como texto, para que cada una se pueda tocar.
struct FlowLayout: Layout {
    var spacing: CGFloat = 4
    var lineSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > width, x > 0 { x = 0; y += row + lineSpacing; row = 0 }
            x += size.width + spacing
            row = max(row, size.height)
        }
        return CGSize(width: width, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += row + lineSpacing; row = 0 }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            row = max(row, size.height)
        }
    }
}

enum ProgressFormat {
    static func shortDate(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "es_MX")))
    }
}

private extension String {
    var capitalizedFirstLetter: String { prefix(1).uppercased() + dropFirst() }
}
