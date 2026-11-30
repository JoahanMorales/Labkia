import Foundation
import LabkiaCore
import Observation
import os

/// Un guion con su versión actual, para elegir de cuál se ve el progreso.
struct ProgressScript: Identifiable, Equatable {
    var script: Script
    var version: ScriptVersion
    var id: UUID { script.id }
}

/// Una palabra del guion que se puede tocar en el mapa de calor.
struct WordRef: Identifiable, Hashable {
    var segmentIndex: Int
    var wordIndex: Int
    var id: String { "\(segmentIndex)#\(wordIndex)" }
}

/// Lo que pasó en una palabra en un ensayo: para la historia al tocarla.
struct WordSessionStat: Identifiable {
    var sessionID: UUID
    var date: Date
    var number: Int
    var cues: Int
    var maxLevel: CueLevel?
    var id: UUID { sessionID }
}

/// El tablero «Tu progreso» (IDEA §5.4): todo sale de los hechos guardados vía `InsightsEngine`; sin sesiones dice
/// «sin datos todavía». Las demostraciones nunca cuentan.
@MainActor @Observable
final class ProgressModel {
    private(set) var scripts: [ProgressScript] = []
    private(set) var selectedID: UUID?
    private(set) var report: InsightsReport = .empty
    private(set) var sessions: [SessionCues] = []
    private(set) var loaded = false
    private(set) var failed = false

    private let store: any EventStore
    private let now: @Sendable () -> Date
    private let log = Logger(subsystem: "com.labkia.app", category: "Progress")
    private var heatIndex: [WordRef: Int] = [:]

    init(store: any EventStore, now: @escaping @Sendable () -> Date = Date.init) {
        self.store = store
        self.now = now
    }

    var selected: ProgressScript? { scripts.first { $0.id == selectedID } }
    var segments: [Segment] { selected?.version.segments ?? [] }
    var hasData: Bool { report.insights.hasData }

    // MARK: Cargar

    func load() async {
        do {
            var result: [ProgressScript] = []
            for script in try await store.scripts() {
                if let version = try await store.versions(scriptID: script.id).first(where: { $0.id == script.currentVersionID }) {
                    result.append(ProgressScript(script: script, version: version))
                }
            }
            scripts = result.sorted { a, b in
                switch (a.script.presentationDate, b.script.presentationDate) {
                case let (x?, y?): x < y
                case (.some, nil): true
                case (nil, .some): false
                case (nil, nil): a.script.createdAt > b.script.createdAt
                }
            }
            if selectedID == nil || !scripts.contains(where: { $0.id == selectedID }) { selectedID = scripts.first?.id }
            try await analyze()
            failed = false
        } catch {
            log.error("load: \(error.localizedDescription)")
            failed = true
        }
        loaded = true
    }

    func select(_ id: UUID) async {
        selectedID = id
        do { try await analyze() } catch { failed = true }
    }

    private func analyze() async throws {
        guard let selected else { report = .empty; sessions = []; heatIndex = [:]; return }
        var withCues: [SessionCues] = []
        for session in try await store.sessions(scriptID: selected.id) where session.mode != .demostracion {
            let cues = try await store.records(sessionID: session.id).compactMap { record -> CueEvent? in
                if case .cueEvent(let cue) = record { cue } else { nil }
            }
            withCues.append(SessionCues(session: session, cues: cues))
        }
        sessions = withCues.sorted { $0.session.startedAt < $1.session.startedAt }
        report = InsightsEngine.analyze(scriptID: selected.id, segments: selected.version.segments, sessions: sessions,
                                        today: now(), presentationDate: selected.script.presentationDate)
        heatIndex = Dictionary(report.heat.map { (WordRef(segmentIndex: $0.segmentIndex, wordIndex: $0.wordIndex), $0.cues) },
                               uniquingKeysWith: +)
    }

    // MARK: Derivados para la pantalla

    /// Trabas de esta palabra en los últimos ensayos (el mapa de calor).
    func heat(_ word: WordRef) -> Int { heatIndex[word] ?? 0 }

    /// Las palabras del guion a partir de una posición (texto tal cual, para mostrarlas).
    func words(segment: Int, from word: Int, count: Int) -> String {
        guard let segment = segments.first(where: { $0.index == segment }) else { return "" }
        return Self.tokens(segment.text).dropFirst(word).prefix(count).joined(separator: " ")
    }

    /// Cada ensayo que pasó por esa palabra: cuántas pistas tuvo ahí y su escalón más alto.
    func history(_ word: WordRef) -> [WordSessionStat] {
        guard let stableID = segments.first(where: { $0.index == word.segmentIndex })?.stableID else { return [] }
        return sessions.enumerated().map { number, entry in
            let here = entry.cues.filter { $0.segmentStableID == stableID && $0.wordIndex == word.wordIndex }
            return WordSessionStat(sessionID: entry.session.id, date: entry.session.startedAt, number: number + 1,
                                   cues: here.count, maxLevel: here.map(\.maxLevel).max())
        }
    }

    /// Si en el último ensayo completo esa palabra ya no necesitó pista (`InsightsEngine`).
    func improvesWithoutHelp(_ word: WordRef) -> Bool {
        guard let stableID = segments.first(where: { $0.index == word.segmentIndex })?.stableID else { return false }
        return report.improvingWithoutHelp.contains("\(stableID)#\(word.wordIndex)")
    }

    /// Trabas por sección en los últimos ensayos (suma del mapa de calor).
    var sectionTotals: [(section: Int, cues: Int)] {
        var sectionOf: [Int: Int] = [:]
        var section = 0
        for segment in segments.sorted(by: { $0.index < $1.index }) {
            if segment.isSectionStart, segment.index > 0 { section += 1 }
            sectionOf[segment.index] = section
        }
        var totals = Array(repeating: 0, count: section + 1)
        for (word, cues) in heatIndex { if let s = sectionOf[word.segmentIndex] { totals[s] += cues } }
        return totals.enumerated().map { ($0.offset, $0.element) }
    }

    func segmentIndex(of stableID: String) -> Int? { segments.first { $0.stableID == stableID }?.index }

    /// Ensayar un punto: empieza una oración antes, para practicar también el puente que lleva a él.
    func practiceRequest(for word: WordRef) -> RehearsalRequest? {
        guard let selected else { return nil }
        return RehearsalRequest(scriptID: selected.id, version: selected.version, mode: .loDificil,
                                startingAt: max(0, word.segmentIndex - 1))
    }

    static func tokens(_ text: String) -> [String] { text.split(separator: " ").map(String.init) }
}
