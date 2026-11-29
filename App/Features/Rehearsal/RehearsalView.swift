import LabkiaCore
import SwiftUI

/// El ensayo (receta «Ensayo» de DESIGN.md, Hero: la oración actual resaltada). Siempre en escena oscura: la pista es
/// lo más grande y lo único que cambia al trabarte, para leerse con el teléfono en la mesa. Funciona con la pantalla
/// bloqueada (audio en segundo plano) y un háptico sutil, desactivable, acompaña cada pista.
struct RehearsalView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("labkiaHaptics") private var haptics = true
    @State private var model: RehearsalModel
    /// Al terminar: la sesión guardada (el resumen, LBK-021, la abre).
    let onFinish: (Session?) -> Void
    /// Si se niega el micrófono: abrir el modo demostración (LBK-020). Sin él, solo se ofrece Ajustes.
    let onDemo: (() -> Void)?

    init(request: RehearsalRequest, store: any EventStore, onFinish: @escaping (Session?) -> Void,
         onDemo: (() -> Void)? = nil) {
        _model = State(initialValue: RehearsalModel(request: request, store: store))
        self.onFinish = onFinish
        self.onDemo = onDemo
    }

    #if DEBUG
    init(model: RehearsalModel) {
        _model = State(initialValue: model)
        onFinish = { _ in }
        onDemo = {}
    }
    #endif

    var body: some View {
        ZStack {
            theme.stage
                .overlay {
                    Ellipse().fill(RadialGradient(colors: [theme.spot.opacity(0.2), theme.spot.opacity(0)],
                                                  center: .center, startRadius: 0, endRadius: 240))
                        .frame(width: 520, height: 440).offset(y: -130)
                }
                .clipped()
                .ignoresSafeArea()
                .accessibilityHidden(true)
            content
                .padding(.horizontal, 22).padding(.vertical, 8)
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        }
        .environment(\.colorScheme, .dark)
        .sensoryFeedback(.impact(weight: .light), trigger: model.cueCount) { _, _ in haptics }
        .task { await model.appear() }
        .onChange(of: model.phase) { _, phase in
            if phase == .finished { onFinish(model.session) }
        }
        .statusBarHidden(model.phase == .rehearsing || model.phase == .calibrating)
    }

    @ViewBuilder private var content: some View {
        switch model.phase {
        case .primer: primer
        case .denied: denied
        case .failed(let message): failed(message)
        default: stage
        }
    }

    // MARK: En escena

    private var stage: some View {
        VStack(spacing: 0) {
            HStack {
                Circle().fill(theme.spot).frame(width: 8, height: 8)
                Text("EN ESCENA").font(theme.body(.caption).weight(.bold)).tracking(1.2)
                Spacer()
                Text(Self.clock(model.elapsed)).font(theme.title(.title3).monospacedDigit())
                    .accessibilityLabel("Tiempo \(Self.clock(model.elapsed))")
            }
            .foregroundStyle(theme.stageInk)
            if !model.recognitionAvailable, model.phase != .preparing {
                Text("Sin reconocimiento de voz: te ayudo solo con los silencios.")
                    .font(theme.body(.footnote)).foregroundStyle(theme.stageSoft)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
            }
            Spacer()
            cueArea.frame(minHeight: 150).padding(.bottom, 24)
            sentence
            Spacer()
            RehearsalTimeline(segments: model.segments, current: model.alignment?.segmentIndex ?? 0)
            Text("Oración \((model.alignment?.segmentIndex ?? 0) + 1) de \(model.segments.count)")
                .font(theme.body(.caption)).foregroundStyle(theme.stageDim).padding(.top, 8)
            Button {
                Task { await model.finish() }
            } label: {
                Group {
                    if model.phase == .finishing { ProgressView().tint(theme.stageInk) } else { Text("Terminar") }
                }
                .font(theme.body(.headline)).frame(maxWidth: .infinity).padding(.vertical, 15)
            }
            .foregroundStyle(theme.stageInk)
            .background(theme.stageInk.opacity(0.12), in: .capsule)
            .disabled(model.phase == .finishing || model.phase == .preparing)
            .padding(.top, 16)
        }
    }

    @ViewBuilder private var cueArea: some View {
        switch model.phase {
        case .preparing:
            VStack(spacing: 10) {
                ProgressView().tint(theme.spot)
                Text("Preparando el micrófono").font(theme.body(.subheadline)).foregroundStyle(theme.stageSoft)
            }
        case .calibrating:
            VStack(spacing: 8) {
                Text("Calibrando").font(theme.title(.largeTitle)).foregroundStyle(theme.spot)
                Text("Quédate en silencio 2 segundos para medir el ruido de fondo.")
                    .font(theme.body(.subheadline)).foregroundStyle(theme.stageSoft).multilineTextAlignment(.center)
            }
            .accessibilityElement(children: .combine)
        default:
            if let cue = model.activeCue {
                VStack(spacing: 8) {
                    Text(cue.text).font(.system(size: Self.cueSize(cue.level), weight: .bold, design: .rounded))
                        .foregroundStyle(theme.spot).multilineTextAlignment(.center)
                        .minimumScaleFactor(0.5).lineLimit(5)
                    HStack(spacing: 8) {
                        Text(Self.label(for: cue)).font(theme.body(.caption).weight(.bold)).tracking(1.2)
                            .foregroundStyle(theme.stageSoft)
                        CueLadder(level: Self.step(cue.level))
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(Self.label(for: cue).capitalized): \(cue.text)")
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            }
        }
    }

    /// La oración actual: lo dicho en tinta, lo que sigue atenuado.
    private var sentence: some View {
        let index = model.alignment?.segmentIndex ?? 0
        let said = model.alignment?.wordIndex ?? 0
        let segment = model.segments.first { $0.index == index }
        let tokens = segment?.text.split(separator: " ").map(String.init) ?? []
        var spoken = AttributedString(tokens.prefix(said).joined(separator: " "))
        spoken.foregroundColor = theme.stageInk
        var rest = AttributedString((said > 0 && said < tokens.count ? " " : "") + tokens.dropFirst(said).joined(separator: " "))
        rest.foregroundColor = theme.stageSoft
        return Text(spoken + rest).font(theme.title(.title2).weight(.medium))
            .multilineTextAlignment(.center).lineSpacing(6)
            .accessibilityLabel(segment?.text ?? "")
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: said)
    }

    // MARK: Permisos y errores

    private var primer: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Text("Para soplarte necesito escucharte").font(theme.title(.title)).foregroundStyle(theme.stageInk)
            point("mic.fill", "Micrófono", "Para saber en qué parte de tu guion vas y notar cuando te quedas callado.")
            point("text.bubble.fill", "Reconocimiento de voz", "Para seguir tu guion palabra por palabra. Sin él, te ayudo solo con los silencios.")
            point("lock.fill", "Todo se queda en tu iPhone", "El audio no se guarda ni sale del teléfono.")
            Spacer()
            stageButton("Empezar") { Task { await model.requestPermissionsAndStart() } }
            Button("Ahora no") { dismiss() }.font(theme.body(.subheadline)).foregroundStyle(theme.stageSoft)
                .frame(maxWidth: .infinity)
        }
    }

    private var denied: some View {
        VStack(alignment: .leading, spacing: 16) {
            Spacer()
            Text("Sin micrófono no puedo escucharte").font(theme.title(.title)).foregroundStyle(theme.stageInk)
            Text("Actívalo en Ajustes › Labkia › Micrófono. Mientras, puedes ver cómo funciona con el modo demostración.")
                .font(theme.body(.body)).foregroundStyle(theme.stageSoft)
            Spacer()
            stageButton("Abrir Ajustes") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            if let onDemo {
                Button("Ver la demostración", action: onDemo).font(theme.body(.headline)).foregroundStyle(theme.spot)
                    .frame(maxWidth: .infinity).padding(.vertical, 8)
            }
            Button("Cerrar") { dismiss() }.font(theme.body(.subheadline)).foregroundStyle(theme.stageSoft)
                .frame(maxWidth: .infinity)
        }
    }

    private func failed(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Spacer()
            Text("Algo salió mal").font(theme.title(.title)).foregroundStyle(theme.stageInk)
            Text(message).font(theme.body(.body)).foregroundStyle(theme.stageSoft)
            Spacer()
            stageButton("Cerrar") { onFinish(model.session) }
        }
    }

    private func point(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol).font(.title3).foregroundStyle(theme.spot).frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(theme.body(.headline)).foregroundStyle(theme.stageInk)
                Text(detail).font(theme.body(.subheadline)).foregroundStyle(theme.stageSoft)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func stageButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(theme.body(.headline)).frame(maxWidth: .infinity).padding(.vertical, 15)
        }
        .foregroundStyle(theme.stage)
        .background(theme.spot, in: .capsule)
    }

    // MARK: Formato

    static func clock(_ seconds: Double) -> String {
        let total = max(0, Int(seconds))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    static func label(for cue: Cue) -> String {
        if cue.anticipated { return "PISTA ANTICIPADA" }
        switch cue.level {
        case .corta: return "PISTA CORTA"
        case .media: return "PISTA MEDIA"
        case .larga: return "PISTA LARGA"
        }
    }

    /// La pista es siempre lo más grande y nunca menos de 56 pt (DESIGN.md); si una larga no cabe, se encoge sola.
    static func cueSize(_ level: CueLevel) -> CGFloat {
        level == .corta ? 66 : 56
    }

    static func step(_ level: CueLevel) -> Int {
        switch level {
        case .corta: 1
        case .media: 2
        case .larga: 3
        }
    }
}

/// La presentación completa: un segmento por oración, agrupados por sección, con el punto donde vas.
struct RehearsalTimeline: View {
    @Environment(\.theme) private var theme
    let segments: [Segment]
    let current: Int

    private var sections: [[Segment]] {
        segments.reduce(into: [[Segment]]()) { groups, segment in
            if segment.isSectionStart || groups.isEmpty { groups.append([segment]) } else { groups[groups.count - 1].append(segment) }
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(sections.enumerated()), id: \.offset) { _, section in
                HStack(spacing: 2) {
                    ForEach(section, id: \.index) { segment in
                        Capsule()
                            .fill(segment.index < current ? theme.spot
                                  : segment.index == current ? theme.stageInk : theme.stageDim.opacity(0.4))
                            .frame(height: segment.index == current ? 8 : 4)
                    }
                }
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}
