import LabkiaCore
import SwiftUI

/// Un guion guardado (receta flow, Hero: el guion partido en oraciones numeradas desde 1) con el estado de sus pistas:
/// preparando, «Pistas listas» o error con reintento.
struct ScriptDetailView: View {
    @Environment(\.theme) private var theme
    let library: ScriptLibrary
    let scriptID: UUID
    let onEdit: (ScriptItem) -> Void
    let onRehearse: (ScriptItem) -> Void

    private var item: ScriptItem? { library.items.first { $0.id == scriptID } }

    var body: some View {
        Group {
            if let item {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        header(item)
                        CueAudioBanner(state: library.cueState(for: item.id)) {
                            Task { await library.prepareCues(for: item) }
                        }
                        PrimaryButton(title: "Ensayar", systemImage: "theatermasks.fill") { onRehearse(item) }
                        sentences(item)
                    }
                    .padding(.horizontal, 20).padding(.vertical, 8)
                }
                .toolbar {
                    ToolbarItem(placement: .primaryAction) { Button("Editar") { onEdit(item) } }
                }
                .task(id: item.version.id) {
                    if library.cueState(for: item.id) == .idle { await library.prepareCues(for: item) }
                }
            } else {
                ContentUnavailableView("Este guion ya no existe", systemImage: "doc.questionmark")
            }
        }
        .background(theme.background.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }

    private func header(_ item: ScriptItem) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(item.script.title).font(theme.title(.title)).foregroundStyle(theme.ink)
                .accessibilityAddTraits(.isHeader)
            Text(subtitle(item)).font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
        }
    }

    private func subtitle(_ item: ScriptItem) -> String {
        let count = item.version.segments.count
        let sentences = count == 1 ? "1 oración" : "\(count) oraciones"
        guard let date = item.script.presentationDate else { return "\(sentences) · sin fecha de presentación" }
        return "\(sentences) · presentación el \(ScriptFormat.longDate(date))"
    }

    /// El hero: oraciones numeradas desde 1; una sección nueva deja aire y una línea.
    private func sentences(_ item: ScriptItem) -> some View {
        LabkiaCard {
            ForEach(item.version.segments, id: \.index) { segment in
                if segment.isSectionStart, segment.index > 0 {
                    Rectangle().fill(theme.line).frame(height: 1).padding(.vertical, 6)
                }
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("\(segment.index + 1)").font(theme.body(.subheadline).monospacedDigit().weight(.semibold))
                        .foregroundStyle(theme.inkSoft).frame(minWidth: 24, alignment: .trailing)
                    Text(segment.text).font(theme.body(.body)).foregroundStyle(theme.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Oración \(segment.index + 1). \(segment.text)")
            }
        }
    }
}

/// El estado del audio de las pistas.
private struct CueAudioBanner: View {
    @Environment(\.theme) private var theme
    let state: CueAudioState
    let retry: () -> Void

    var body: some View {
        switch state {
        case .idle:
            EmptyView()
        case .generating(let done, let total):
            VStack(alignment: .leading, spacing: 8) {
                Text("Preparando pistas · \(done) de \(total)").font(theme.body(.subheadline).weight(.semibold))
                    .foregroundStyle(theme.ink)
                ProgressView(value: Double(done), total: Double(max(total, 1))).tint(theme.cue)
            }
            .padding(16)
            .background(theme.surface, in: .rect(cornerRadius: 18))
            .accessibilityElement(children: .combine)
        case .ready:
            Label("Pistas listas", systemImage: "checkmark.circle.fill")
                .font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.cue)
                .padding(.horizontal, 16).padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.cueGlow, in: .rect(cornerRadius: 18))
        case .failed:
            VStack(alignment: .leading, spacing: 8) {
                Text("No se pudieron preparar las pistas").font(theme.body(.subheadline).weight(.semibold))
                    .foregroundStyle(theme.ink)
                Text("Puedes ensayar igual: cuando te trabes sonará un tono corto.")
                    .font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
                Button("Reintentar", action: retry).font(theme.body(.subheadline).weight(.semibold))
                    .foregroundStyle(theme.cue)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.surface, in: .rect(cornerRadius: 18))
        }
    }
}
