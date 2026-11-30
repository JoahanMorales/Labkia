import LabkiaCore
import SwiftUI

/// Sección de Ajustes "Ayudar a mejorar Labkia": el interruptor (apagado por defecto), qué sale y qué no, y la lista
/// de sesiones que puedes compartir. Ajustes (LBK-028) la coloca con `ExportView(store:)` usando el store de la app.
struct ExportView: View {
    @Environment(\.theme) private var theme
    @State private var model: ExportModel

    init(store: any EventStore, defaults: UserDefaults = .standard) {
        _model = State(initialValue: ExportModel(store: store, defaults: defaults))
    }

    var body: some View {
        LabkiaCard {
            Toggle(isOn: $model.consent) {
                Text("Ayudar a mejorar Labkia")
                    .font(theme.title(.title3)).foregroundStyle(theme.ink)
            }
            .tint(theme.cue)
            .accessibilityHint("Permite compartir tus ensayos, sin audio, para afinar cuándo dar pistas.")

            Text("Comparte un ensayo con el equipo para afinar cuándo dar pistas. Sale dónde ibas en el guion, las pausas medidas, las muletillas y tus respuestas a «¿la necesitabas?». Nunca el audio ni lo que dijiste fuera del guion.")
                .font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            if model.consent {
                Divider().overlay(theme.line)
                sessions
                Text("Nada sale de tu iPhone hasta que tú lo compartas.")
                    .font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
            }
        }
        .task { await model.load() }
    }

    @ViewBuilder private var sessions: some View {
        if model.loaded && model.rows.isEmpty {
            Text("Todavía no tienes ensayos para compartir. Las demostraciones no cuentan.")
                .font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
        } else {
            ForEach(model.rows) { row in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.scriptTitle).font(theme.body(.headline)).foregroundStyle(theme.ink)
                        Text("\(ExportModel.modeName(row.session.mode)) · \(row.session.startedAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
                            .lineLimit(1).minimumScaleFactor(0.8)
                    }
                    Spacer(minLength: 8)
                    ShareLink(item: model.file(for: row),
                              preview: SharePreview(Text("Ensayo de Labkia sin audio"),
                                                    image: Image(systemName: "waveform.path"))) {
                        Label("Compartir", systemImage: "square.and.arrow.up")
                            .font(theme.body(.subheadline).weight(.semibold))
                            .padding(.horizontal, 14).padding(.vertical, 8)
                    }
                    .foregroundStyle(theme.ink)
                    .background(theme.cueGlow, in: .capsule)
                    .accessibilityLabel("Compartir \(row.scriptTitle), sin audio")
                }
                .padding(.vertical, 4)
            }
        }
    }
}

#Preview("Ayudar a mejorar Labkia") {
    ScrollView { ExportView(store: InMemoryEventStore()).padding() }
        .background(Theme.current.background)
        .environment(\.theme, Theme.current)
}
