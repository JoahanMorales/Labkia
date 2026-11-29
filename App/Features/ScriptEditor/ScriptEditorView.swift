import LabkiaCore
import SwiftUI

/// Pegar o editar un guion: título, texto y fecha de presentación opcional. Al guardar, el guion se parte en
/// oraciones (`ScriptSegmenter`) y se guarda una versión nueva; las oraciones que no cambian conservan su historial.
struct ScriptEditorView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let library: ScriptLibrary
    let existing: ScriptItem?
    let onSaved: (ScriptItem) -> Void

    @State private var title: String
    @State private var text: String
    @State private var hasDate: Bool
    @State private var date: Date
    @State private var saving = false
    @State private var failed = false
    @FocusState private var focusedText: Bool

    init(library: ScriptLibrary, existing: ScriptItem?, onSaved: @escaping (ScriptItem) -> Void) {
        self.library = library
        self.existing = existing
        self.onSaved = onSaved
        _title = State(initialValue: existing?.script.title ?? "")
        _text = State(initialValue: existing?.version.text ?? "")
        _hasDate = State(initialValue: existing?.script.presentationDate != nil)
        _date = State(initialValue: existing?.script.presentationDate
                      ?? Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date())
    }

    private var sentenceCount: Int { ScriptSegmenter.segment(text).count }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    field("Título") {
                        TextField("Pitch de mi proyecto", text: $title)
                            .font(theme.body(.body)).foregroundStyle(theme.ink)
                    }
                    field(existing == nil ? "Tu guion" : "Tu guion · las oraciones que no cambies conservan su historial") {
                        ZStack(alignment: .topLeading) {
                            if text.isEmpty {
                                Text("Pega aquí el texto de tu presentación. Una línea en blanco separa las secciones.")
                                    .font(theme.body(.body)).foregroundStyle(theme.inkFaint)
                                    .padding(.top, 8).padding(.leading, 5)
                                    .accessibilityHidden(true)
                            }
                            TextEditor(text: $text)
                                .font(theme.body(.body)).foregroundStyle(theme.ink)
                                .scrollContentBackground(.hidden)
                                .frame(minHeight: 240)
                                .focused($focusedText)
                                .accessibilityLabel("Texto del guion")
                        }
                    }
                    Text(sentenceCount == 1 ? "1 oración" : "\(sentenceCount) oraciones")
                        .font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
                        .padding(.leading, 4)
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle("Tengo fecha de presentación", isOn: $hasDate.animation())
                            .font(theme.body(.body)).foregroundStyle(theme.ink).tint(theme.cue)
                        if hasDate {
                            DatePicker("Fecha", selection: $date, in: Calendar.current.startOfDay(for: Date())...,
                                       displayedComponents: .date)
                                .font(theme.body(.body)).foregroundStyle(theme.ink)
                                .environment(\.locale, ScriptFormat.locale)
                        }
                    }
                    .padding(16)
                    .background(theme.surface, in: .rect(cornerRadius: 18))
                }
                .padding(.horizontal, 20).padding(.vertical, 12)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(theme.background.ignoresSafeArea())
            .navigationTitle(existing == nil ? "Nuevo guion" : "Editar guion")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { Task { await save() } }
                        .disabled(sentenceCount == 0 || saving)
                }
            }
            .alert("No se pudo guardar", isPresented: $failed) {
                Button("Entendido", role: .cancel) {}
            } message: {
                Text("Tu texto sigue aquí. Intenta guardar de nuevo.")
            }
        }
        .interactiveDismissDisabled(!text.isEmpty && existing == nil)
    }

    private func field<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(theme.body(.footnote)).foregroundStyle(theme.inkSoft).padding(.leading, 4)
            content()
                .padding(.horizontal, 12).padding(.vertical, 10)
                .background(theme.surface, in: .rect(cornerRadius: 18))
        }
    }

    private func save() async {
        saving = true
        defer { saving = false }
        do {
            if let item = try await library.save(title: title, text: text,
                                                 presentationDate: hasDate ? date : nil,
                                                 editing: existing?.script) {
                onSaved(item)
            }
        } catch {
            failed = true
        }
    }
}
