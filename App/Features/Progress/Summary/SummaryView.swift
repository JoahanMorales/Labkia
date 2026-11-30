import LabkiaCore
import SwiftUI

/// Paso 5 en pantalla (IDEA §4, receta «Resumen» de DESIGN.md): al terminar un ensayo, dónde te trabaste, el guion
/// coloreado por oración (dominada, casi, se traba) y cada pista con «¿La necesitabas?». Responder es opcional.
/// Se abre con el store y el guion; sin `sessionID` muestra la última sesión terminada.
struct SummaryView: View {
    @Environment(\.theme) private var theme
    @State private var model: SessionSummaryModel
    /// Abre el ensayo desde el estado vacío; sin él, el estado vacío no muestra botón.
    private let onRehearse: (() -> Void)?

    init(model: SessionSummaryModel, onRehearse: (() -> Void)? = nil) {
        _model = State(initialValue: model)
        self.onRehearse = onRehearse
    }

    init(store: any EventStore, scriptID: UUID, sessionID: UUID? = nil, onRehearse: (() -> Void)? = nil) {
        self.init(model: SessionSummaryModel(store: store, scriptID: scriptID, sessionID: sessionID),
                  onRehearse: onRehearse)
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(theme.background.ignoresSafeArea())
            .task { await model.load() }
    }

    @ViewBuilder private var content: some View {
        switch model.phase {
        case .loading:
            ProgressView()
        case .failed:
            ContentUnavailableView {
                Label(String(localized: "summary.failed.title", table: "Summary"), systemImage: "exclamationmark.triangle")
            } description: {
                Text(String(localized: "summary.failed.body", table: "Summary"))
            } actions: {
                Button(String(localized: "summary.retry", table: "Summary")) { Task { await model.load() } }
            }
            .foregroundStyle(theme.ink)
        case .empty:
            ContentUnavailableView {
                Text(String(localized: "summary.empty.title", table: "Summary")).font(theme.title(.title2))
            } description: {
                Text(String(localized: "summary.empty.body", table: "Summary")).font(theme.body())
            } actions: {
                if let onRehearse {
                    PrimaryButton(title: String(localized: "summary.empty.action", table: "Summary"),
                                  action: onRehearse)
                        .frame(width: 240)
                }
            }
            .foregroundStyle(theme.ink)
        case .ready:
            ready
        }
    }

    private var ready: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    troubleSection
                    SummaryScriptCard(sentences: model.sentences).id("script")
                    cueSection.id("cues")
                }
                .padding(.horizontal, 20).padding(.vertical, 8)
            }
            .onAppear {
                // Capturas: `-labkiaSummaryScroll script|cues` baja al guion o a las pistas (solo Debug).
                #if DEBUG
                if let target = UserDefaults.standard.string(forKey: "labkiaSummaryScroll") {
                    proxy.scrollTo(target, anchor: .top)
                }
                #endif
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(String(localized: "summary.title", table: "Summary")).font(theme.title()).foregroundStyle(theme.ink)
            if let session = model.session {
                let date = session.startedAt.formatted(.dateTime.day().month(.wide))
                Text(String(localized: "summary.subtitle \(date) \(model.scriptTitle) \(model.rehearsalNumber)",
                            table: "Summary"))
                    .font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    // MARK: Dónde te trabaste

    @ViewBuilder private var troubleSection: some View {
        sectionTitle(String(localized: "summary.trouble.title", table: "Summary"))
        if model.trouble.isEmpty {
            LabkiaCard {
                Text(String(localized: "summary.trouble.none", table: "Summary"))
                    .font(theme.body()).foregroundStyle(theme.inkSoft)
            }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(model.trouble) { item in
                    if item.rank > 1 { Divider().overlay(theme.line).padding(.leading, 50) }
                    SummaryTroubleRow(item: item)
                }
            }
            .background(theme.surface, in: .rect(cornerRadius: theme.cornerRadius))
        }
    }

    // MARK: Pistas

    @ViewBuilder private var cueSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionTitle(String(localized: "summary.cues.title", table: "Summary"))
            if !model.cues.isEmpty {
                Text(String(localized: "summary.cues.optional", table: "Summary"))
                    .font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
            }
        }
        .padding(.top, 4)
        if model.saveFailed {
            Text(String(localized: "summary.cues.saveFailed", table: "Summary"))
                .font(theme.body(.footnote).weight(.semibold)).foregroundStyle(theme.ink)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.cueGlow, in: .rect(cornerRadius: 18))
        }
        if model.cues.isEmpty {
            LabkiaCard {
                Text(String(localized: "summary.cues.none", table: "Summary"))
                    .font(theme.body()).foregroundStyle(theme.inkSoft)
            }
        } else {
            VStack(spacing: 0) {
                ForEach(Array(model.cues.enumerated()), id: \.element.id) { offset, cue in
                    if offset > 0 { Divider().overlay(theme.line).padding(.leading, 18) }
                    SummaryCueRow(cue: cue) { needed in Task { await model.answer(cue.id, needed: needed) } }
                }
            }
            .background(theme.surface, in: .rect(cornerRadius: theme.cornerRadius))
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title).font(theme.title(.title3)).foregroundStyle(theme.ink).padding(.top, 4)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Nombre del escalón de la pista, para leerse en una frase («pista media»).
enum SummaryFormat {
    static func level(_ level: CueLevel) -> String {
        switch level {
        case .corta: String(localized: "summary.level.corta", table: "Summary")
        case .media: String(localized: "summary.level.media", table: "Summary")
        case .larga: String(localized: "summary.level.larga", table: "Summary")
        }
    }

    static func ladderStep(_ level: CueLevel) -> Int {
        (CueLevel.allCases.firstIndex(of: level) ?? 0) + 1
    }

    /// La oración alrededor de una palabra: hasta `context` palabras antes y después, con «…» si se corta.
    static func excerpt(_ sentence: SummarySentence, word index: Int, context: Int = 4) -> (String, String, String) {
        let words = sentence.displayWords
        guard words.indices.contains(index) else { return ("", sentence.segment.text, "") }
        let start = max(0, index - context), end = min(words.count, index + 1 + context)
        var before = words[start..<index].joined(separator: " ")
        var after = words[(index + 1)..<end].joined(separator: " ")
        if start > 0 { before = "…" + before }
        if end < words.count { after += "…" }
        return (before, words[index], after)
    }
}

/// La oración con la palabra donde te trabaste en negrita y su color, y el resto en tinta suave.
private struct SummaryExcerpt: View {
    @Environment(\.theme) private var theme
    let sentence: SummarySentence
    let wordIndex: Int
    var style: Font.TextStyle = .title3

    var body: some View {
        let (before, word, after) = SummaryFormat.excerpt(sentence, word: wordIndex)
        Text("\(Text(before.isEmpty ? "" : before + " ").foregroundStyle(theme.inkSoft))\(Text(word).foregroundStyle(theme.heatStuckInk).bold())\(Text(after.isEmpty ? "" : " " + after).foregroundStyle(theme.inkSoft))")
            .font(theme.title(style).weight(.medium))
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Una de las 3 palabras con más trabas, compacta: número, la palabra en su oración, dónde y cuántas veces.
private struct SummaryTroubleRow: View {
    @Environment(\.theme) private var theme
    let item: SummaryTrouble

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(item.rank)").font(theme.body(.caption).weight(.bold)).foregroundStyle(theme.surface)
                .frame(width: 22, height: 22).background(Circle().fill(theme.heatStuckInk))
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 6 }
            VStack(alignment: .leading, spacing: 3) {
                SummaryExcerpt(sentence: item.sentence, wordIndex: item.point.wordIndex, style: .body)
                Text("\(String(localized: "summary.sentence \(item.sentence.number)", table: "Summary")) · \(String(localized: "summary.trouble.detail \(item.point.cueCount) \(SummaryFormat.level(item.point.maxLevel))", table: "Summary"))")
                    .font(theme.body(.caption)).foregroundStyle(theme.inkSoft)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// El guion completo como mapa de calor, con leyenda y la cuenta de oraciones en cada estado (no solo color).
private struct SummaryScriptCard: View {
    @Environment(\.theme) private var theme
    let sentences: [SummarySentence]

    var body: some View {
        LabkiaCard {
            Text(String(localized: "summary.script.title", table: "Summary"))
                .font(theme.title(.headline)).foregroundStyle(theme.ink)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 4) {
                HeatLegend()
                Text(counts).font(theme.body(.caption).monospacedDigit()).foregroundStyle(theme.inkSoft)
            }
            .accessibilityHidden(true)
            HeatScript(words: heatWords, style: .callout)
                .accessibilityLabel(String(localized: "summary.script.a11y", table: "Summary"))
                .accessibilityValue(counts)
        }
    }

    private var heatWords: [(String, Int)] {
        sentences.flatMap { sentence in
            let mark = switch sentence.mastery { case .dominada: 0; case .casi: 1; case .seTraba: 2 }
            return sentence.displayWords.map { ($0, mark) }
        }
    }

    private var counts: String {
        let mastered = sentences.count { $0.mastery == .dominada }
        let almost = sentences.count { $0.mastery == .casi }
        let stuck = sentences.count { $0.mastery == .seTraba }
        return String(localized: "summary.script.counts \(mastered) \(almost) \(stuck)", table: "Summary")
    }
}

/// Una pista de la sesión: dónde sonó, qué escalón y «¿La necesitabas?» con Sí y No.
private struct SummaryCueRow: View {
    @Environment(\.theme) private var theme
    let cue: SummaryCue
    let onAnswer: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(place).font(theme.body(.caption)).foregroundStyle(theme.inkSoft)
                    CueLadder(level: SummaryFormat.ladderStep(cue.event.maxLevel))
                }
                if let sentence = cue.sentence {
                    SummaryExcerpt(sentence: sentence, wordIndex: cue.event.wordIndex, style: .body)
                }
            }
            .accessibilityElement(children: .combine)
            HStack(spacing: 8) {
                Text(String(localized: "summary.cues.question", table: "Summary"))
                    .font(theme.body(.subheadline)).foregroundStyle(theme.ink)
                Spacer(minLength: 4)
                answerButton(needed: true)
                answerButton(needed: false)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var place: String {
        let level = SummaryFormat.level(cue.event.maxLevel)
        if let sentence = cue.sentence {
            return String(localized: "summary.cue.place \(sentence.number) \(level)", table: "Summary")
        }
        return level.capitalizedFirstLetter
    }

    private func answerButton(needed: Bool) -> some View {
        let label: CueLabel = needed ? .necesaria : .sobraba
        let selected = cue.answer == label
        let title = needed ? String(localized: "summary.cues.yes", table: "Summary")
                           : String(localized: "summary.cues.no", table: "Summary")
        return Button { onAnswer(needed) } label: {
            HStack(spacing: 4) {
                if selected { Image(systemName: "checkmark").font(.caption.weight(.bold)) }
                Text(title)
            }
            .font(theme.body(.subheadline).weight(selected ? .bold : .semibold))
            .padding(.horizontal, 16).padding(.vertical, 8)
            .frame(minWidth: 64, minHeight: 44)
            .foregroundStyle(selected ? theme.background : theme.cue)
            .background(selected ? theme.ink : theme.cueGlow, in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(needed ? String(localized: "summary.cues.yes.a11y", table: "Summary")
                                   : String(localized: "summary.cues.no.a11y", table: "Summary"))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private extension String {
    var capitalizedFirstLetter: String { prefix(1).uppercased() + dropFirst() }
}

#if DEBUG
#Preview("Resumen") {
    SummaryView(model: SummarySeed.model())
}

#Preview("Resumen vacío") {
    SummaryView(store: InMemoryEventStore(), scriptID: UUID())
}
#endif
