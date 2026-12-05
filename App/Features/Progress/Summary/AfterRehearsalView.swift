import LabkiaCore
import SwiftUI

/// Al terminar un ensayo (LBK-067): el resumen de esa sesión y, abajo, «Ensayar lo difícil» (solo las oraciones donde
/// te trabas) y «Listo». Sin trabas, lo dice el resumen y solo queda volver.
struct AfterRehearsalView: View {
    @Environment(\.theme) private var theme
    @State private var model: AfterRehearsalModel
    /// Abre el ensayo de lo difícil.
    let onRehearseHard: (RehearsalRequest) -> Void
    /// Cierra y vuelve a donde se abrió el ensayo.
    let onDone: () -> Void

    init(model: AfterRehearsalModel, onRehearseHard: @escaping (RehearsalRequest) -> Void, onDone: @escaping () -> Void) {
        _model = State(initialValue: model)
        self.onRehearseHard = onRehearseHard
        self.onDone = onDone
    }

    var body: some View {
        SummaryView(model: model.summary)
            .safeAreaInset(edge: .bottom, spacing: 0) { actions }
            .task { await model.load() }
    }

    private var actions: some View {
        VStack(spacing: 10) {
            if let request = model.hardRequest {
                PrimaryButton(title: "Ensayar lo difícil", systemImage: "play.fill") { onRehearseHard(request) }
                    .accessibilityHint(model.hardCount == 1 ? "Ensaya solo la oración donde te trabas"
                                       : "Ensaya solo las \(model.hardCount) oraciones donde te trabas")
                Button("Listo", action: onDone)
                    .font(theme.body(.headline)).foregroundStyle(theme.cue)
                    .frame(maxWidth: .infinity, minHeight: 44)
            } else {
                PrimaryButton(title: model.loaded ? "Volver a mis guiones" : "Listo", action: onDone)
            }
        }
        .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 8)
        .background(theme.background)
        .overlay(alignment: .top) { Rectangle().fill(theme.line).frame(height: 1) }
    }
}
