import LabkiaCore
import SwiftUI
import UniformTypeIdentifiers

/// Sección de Ajustes "Tus datos": exportar todo a la hoja de compartir y restaurar desde Archivos, con un resumen
/// de lo que se agregó. Ajustes (LBK-028) la coloca con `BackupView(store:)` usando el mismo store de la app.
struct BackupView: View {
    @Environment(\.theme) private var theme
    @State private var model: BackupModel
    @State private var importing = false

    init(store: any EventStore) {
        _model = State(initialValue: BackupModel(store: store))
    }

    var body: some View {
        LabkiaCard {
            Text("Tus datos")
                .font(theme.title(.title3)).foregroundStyle(theme.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Guarda un archivo con todos tus guiones y ensayos donde quieras. Restaurarlo dos veces no duplica nada.")
                .font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            ShareLink(item: model.exportFile,
                      preview: SharePreview(Text("Respaldo de Labkia"), image: Image(systemName: "archivebox"))) {
                Label("Exportar todo", systemImage: "square.and.arrow.up")
                    .font(theme.body(.headline)).frame(maxWidth: .infinity).padding(.vertical, 15)
            }
            .foregroundStyle(theme.background)
            .background(theme.ink, in: .capsule)

            QuietButton(title: String(localized: "Restaurar desde Archivos"), systemImage: "arrow.down.doc") {
                importing = true
            }
            .disabled(model.phase == .restoring)

            if model.phase == .restoring {
                ProgressView("Restaurando…").foregroundStyle(theme.inkSoft)
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url): Task { await model.restore(from: url) }
            case .failure: break   // el usuario canceló o Archivos no respondió; no cambió nada
            }
        }
        .alert(alertTitle, isPresented: alertShown, presenting: model.phase) { _ in
            Button("Listo") { model.dismiss() }
        } message: { phase in
            switch phase {
            case .restored(let summary): Text(BackupModel.describe(summary))
            case .failed(let message): Text(message)
            default: EmptyView()
            }
        }
    }

    private var alertTitle: String {
        if case .failed = model.phase { return String(localized: "No se pudo restaurar") }
        return String(localized: "Respaldo restaurado")
    }

    private var alertShown: Binding<Bool> {
        Binding {
            switch model.phase {
            case .restored, .failed: true
            default: false
            }
        } set: { shown in
            if !shown { model.dismiss() }
        }
    }
}

#Preview("Tus datos") {
    ScrollView { BackupView(store: InMemoryEventStore()).padding() }
        .background(Theme.current.background)
        .environment(\.theme, Theme.current)
}
