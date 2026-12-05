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
    /// Las oraciones con la voz del usuario (LBK-066); se relee al cerrar la grabación o al borrar.
    @State private var recorded = RecordedVoiceStore().recordedIDs()
    @State private var recording: VoiceRecordingModel?
    @State private var confirmingDelete = false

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
                        voiceCard(item)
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
        .sheet(item: $recording, onDismiss: { recorded = RecordedVoiceStore().recordedIDs() }) { model in
            VoiceRecordingView(model: model)
        }
        .confirmationDialog("¿Borrar tu voz de este iPhone?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Borrar mi voz", role: .destructive) {
                RecordedVoiceStore().deleteAll()
                recorded = []
            }
        } message: {
            Text("Se borran las grabaciones de todos tus guiones. Las pistas volverán a sonar con la voz del iPhone.")
        }
        #if DEBUG
        .task { openRecordingFromLaunchArguments() }
        #endif
    }

    /// Tu voz en las pistas: cuántas oraciones ya la tienen, grabar y borrar.
    private func voiceCard(_ item: ScriptItem) -> some View {
        let total = item.version.segments.count
        let done = item.version.segments.filter { recorded.contains($0.stableID) }.count
        return LabkiaCard {
            Label("Tu voz en las pistas", systemImage: "waveform").font(theme.body(.headline)).foregroundStyle(theme.ink)
            Text(done == 0 ? "Lee el guion una vez y las pistas sonarán con tu voz en lugar de la del iPhone."
                 : done == total ? "Las \(total) oraciones suenan con tu voz."
                 : "\(done) de \(total) oraciones suenan con tu voz; las demás, con la del iPhone.")
                .font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
            HStack(spacing: 12) {
                Button {
                    recording = VoiceRecordingModel(segments: item.version.segments)
                } label: {
                    Label(done == 0 ? "Grabar con mi voz" : done == total ? "Volver a grabar" : "Seguir grabando",
                          systemImage: "mic.fill")
                        .font(theme.body(.subheadline).weight(.semibold))
                        .padding(.horizontal, 16).padding(.vertical, 10)
                }
                .foregroundStyle(theme.cue)
                .background(theme.cueGlow, in: .capsule)
                if !recorded.isEmpty {
                    Button("Borrar mi voz") { confirmingDelete = true }
                        .font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.inkSoft)
                }
            }
        }
    }

    #if DEBUG
    /// Capturas: `-labkiaVoice primer|toma|listo` abre la grabación en ese estado, sin micrófono.
    private func openRecordingFromLaunchArguments() {
        guard recording == nil, let item, let state = UserDefaults.standard.string(forKey: "labkiaVoice") else { return }
        let segments = item.version.segments
        switch state {
        case "toma": recording = .preview(.listening, segments: segments, index: min(2, segments.count - 1), recorded: 2)
        case "listo": recording = .preview(.finished, segments: segments, index: segments.count - 1, recorded: segments.count)
        default: recording = .preview(.primer, segments: segments)
        }
    }
    #endif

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
