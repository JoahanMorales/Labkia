import LabkiaCore
import SwiftUI

/// «Ver demostración»: la pantalla de ensayo (mismo diseño y piezas que `RehearsalView`) alimentada por la línea de
/// tiempo de muestra, con la etiqueta «Datos de muestra» siempre visible. Sin micrófono ni permisos.
struct DemoModeView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("labkiaHaptics") private var haptics = true
    @State private var model: DemoModel
    private let autoplay: Bool

    init() {
        _model = State(initialValue: DemoModel())
        autoplay = true
    }

    #if DEBUG
    init(model: DemoModel) {
        _model = State(initialValue: model)
        autoplay = false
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
            VStack(spacing: 0) {
                header
                Spacer()
                cueArea.frame(minHeight: 150).padding(.bottom, 24)
                sentence
                Spacer()
                RehearsalTimeline(segments: model.segments, current: model.alignment?.segmentIndex ?? 0)
                Text("Oración \((model.alignment?.segmentIndex ?? 0) + 1) de \(max(model.segments.count, 1))")
                    .font(theme.body(.caption)).foregroundStyle(theme.stageDim).padding(.top, 8)
                controls.padding(.top, 16)
            }
            .padding(.horizontal, 22).padding(.vertical, 8)
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        }
        .environment(\.colorScheme, .dark)
        .sensoryFeedback(.impact(weight: .light), trigger: model.cueCount) { _, _ in haptics }
        .task { if autoplay { await model.play() } }
        .onDisappear { model.stop() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("DEMOSTRACIÓN").font(theme.body(.caption).weight(.bold)).tracking(1.2)
                    .foregroundStyle(theme.stageInk)
                Spacer()
                Text(RehearsalView.clock(model.elapsed)).font(theme.title(.title3).monospacedDigit())
                    .foregroundStyle(theme.stageInk)
            }
            Label("Datos de muestra", systemImage: "play.rectangle")
                .font(theme.body(.footnote).weight(.semibold)).foregroundStyle(theme.stage)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(theme.spot, in: .capsule)
                .accessibilityLabel("Datos de muestra: es una demostración, no tu voz")
        }
    }

    @ViewBuilder private var cueArea: some View {
        switch model.phase {
        case .preparing:
            VStack(spacing: 10) {
                ProgressView().tint(theme.spot)
                Text("Preparando la demostración").font(theme.body(.subheadline)).foregroundStyle(theme.stageSoft)
            }
        case .failed(let message):
            Text(message).font(theme.body(.body)).foregroundStyle(theme.stageSoft).multilineTextAlignment(.center)
        case .finished:
            VStack(spacing: 8) {
                Text("Así te sopla Labkia").font(theme.title(.title)).foregroundStyle(theme.spot)
                Text("\(model.stalls == 1 ? "Una traba" : "\(model.stalls) trabas") en todo el pitch, \(model.stalls == 1 ? "una pista" : "\(model.stalls) pistas"). Con tu guion y tu voz funciona igual.")
                    .font(theme.body(.subheadline)).foregroundStyle(theme.stageSoft).multilineTextAlignment(.center)
            }
            .accessibilityElement(children: .combine)
        case .playing:
            if let cue = model.activeCue {
                VStack(spacing: 8) {
                    Text(cue.text).font(.system(size: RehearsalView.cueSize(cue.level), weight: .bold, design: .rounded))
                        .foregroundStyle(theme.spot).multilineTextAlignment(.center)
                        .minimumScaleFactor(0.5).lineLimit(5)
                    HStack(spacing: 8) {
                        Text(RehearsalView.label(for: cue)).font(theme.body(.caption).weight(.bold)).tracking(1.2)
                            .foregroundStyle(theme.stageSoft)
                        CueLadder(level: RehearsalView.step(cue.level))
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(RehearsalView.label(for: cue).capitalized): \(cue.text)")
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            }
        }
    }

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

    @ViewBuilder private var controls: some View {
        if model.phase == .finished {
            HStack(spacing: 12) {
                stageButton("Ver de nuevo", filled: true) { Task { await model.play() } }
                stageButton("Salir", filled: false) { dismiss() }
            }
        } else {
            stageButton("Salir", filled: false) { dismiss() }
        }
    }

    private func stageButton(_ title: String, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(theme.body(.headline)).frame(maxWidth: .infinity).padding(.vertical, 15)
        }
        .foregroundStyle(filled ? theme.stage : theme.stageInk)
        .background(filled ? theme.spot : theme.stageInk.opacity(0.12), in: .capsule)
    }
}
