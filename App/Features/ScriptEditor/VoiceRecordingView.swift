import LabkiaCore
import SwiftUI

/// «Grabar con mi voz» (LBK-066, receta flow): una oración a la vez, grande; al callarte pasa a la siguiente.
/// Las pistas de las oraciones grabadas suenan con tu voz.
struct VoiceRecordingView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State var model: VoiceRecordingModel

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            topBar
            switch model.phase {
            case .primer: primer
            case .denied: denied
            case .finished: finished
            case .listening, .processing, .retry: take
            }
        }
        .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(theme.background.ignoresSafeArea())
        .onDisappear { model.stop() }
    }

    private var topBar: some View {
        HStack {
            Text("Tu voz").font(theme.title(.title2)).foregroundStyle(theme.ink).accessibilityAddTraits(.isHeader)
            Spacer()
            Button("Cerrar") { dismiss() }.font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.cue)
                .frame(minWidth: 44, minHeight: 44, alignment: .trailing).contentShape(.rect)
        }
    }

    // MARK: Antes de empezar

    private var primer: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Lee tu guion una vez y las pistas sonarán con tu voz.")
                .font(theme.title(.title)).foregroundStyle(theme.ink)
            LabkiaCard {
                point("text.quote", "Va una oración a la vez. Léela completa y, al callarte, pasa a la siguiente.")
                point("lock.fill", "Tu voz se guarda solo en este iPhone, protegida y fuera de los respaldos.")
                point("trash", "Puedes borrarla cuando quieras desde el guion.")
            }
            Spacer(minLength: 0)
            PrimaryButton(title: "Empezar a grabar", systemImage: "mic.fill") { Task { await model.begin() } }
        }
    }

    private func point(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: symbol).foregroundStyle(theme.cue).frame(width: 22)
            Text(text).font(theme.body(.subheadline)).foregroundStyle(theme.ink)
        }
    }

    private var denied: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Hace falta el micrófono y el reconocimiento de voz.")
                .font(theme.title(.title2)).foregroundStyle(theme.ink)
            Text("Con el micrófono se graba tu voz y con el reconocimiento se sabe dónde empieza cada palabra. Todo pasa en tu iPhone.")
                .font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
            QuietButton(title: "Abrir Ajustes de iOS", systemImage: "gearshape") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: Una toma

    private var take: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Oración \(model.index + 1) de \(model.segments.count)")
                .font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.inkSoft)
            // Barra propia: el carril de `ProgressView` sale gris del sistema, no del tema.
            GeometryReader { proxy in
                Capsule().fill(theme.cue.opacity(0.18))
                    .overlay(alignment: .leading) {
                        Capsule().fill(theme.cue)
                            .frame(width: proxy.size.width * Double(model.index) / Double(max(model.segments.count, 1)))
                    }
            }
            .frame(height: 5)
            .accessibilityHidden(true)
            ScrollView {
                Text(model.segment?.text ?? "")
                    .font(theme.title(.title)).foregroundStyle(theme.ink).lineSpacing(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
            }
            status
            HStack(spacing: 12) {
                QuietButton(title: "Repetir", systemImage: "arrow.counterclockwise") { model.repeatTake() }
                QuietButton(title: "Saltar", systemImage: "forward.end") { model.skip() }
                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder private var status: some View {
        switch model.phase {
        case .processing:
            HStack(spacing: 12) {
                ProgressView().tint(theme.cue)
                Text("Guardando esta oración…").font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.surface, in: .rect(cornerRadius: 18))
        case .retry(let message):
            Label(message, systemImage: "exclamationmark.bubble")
                .font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.ink)
                .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.surface, in: .rect(cornerRadius: 18))
        default:
            HStack(spacing: 12) {
                Image(systemName: "mic.fill").font(.title3).foregroundStyle(theme.cue)
                    .scaleEffect(reduceMotion ? 1 : 1 + model.level * 0.35)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: model.level)
                    .accessibilityHidden(true)
                Text("Te escucho. Al callarte paso a la siguiente.")
                    .font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.cue)
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.cueGlow, in: .rect(cornerRadius: 18))
        }
    }

    // MARK: Al terminar

    private var finished: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(model.recordedCount == model.segments.count ? "Listo: todo el guion tiene tu voz."
                 : "Listo: \(model.recordedCount) de \(model.segments.count) oraciones tienen tu voz.")
                .font(theme.title(.title)).foregroundStyle(theme.ink)
            Text(model.recordedCount == model.segments.count ? "En el próximo ensayo las pistas sonarán con tu voz."
                 : "Las demás suenan con la voz del iPhone. Puedes grabarlas después.")
                .font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
            Spacer(minLength: 0)
            PrimaryButton(title: "Terminar", systemImage: "checkmark") { dismiss() }
        }
    }
}
