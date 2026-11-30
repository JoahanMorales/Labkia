import Foundation
import LabkiaCore
import OSLog

/// Una oración del guion para la pantalla: sus palabras tal como se escribieron, alineadas con `Segment.words`.
struct SummarySentence: Identifiable, Equatable {
    let segment: Segment
    let mastery: SegmentMastery
    /// Una entrada por palabra normalizada; la puntuación suelta («—») se pega a la palabra anterior.
    let displayWords: [String]

    var id: Int { segment.index }
    var number: Int { segment.index + 1 }

    init(segment: Segment, mastery: SegmentMastery) {
        self.segment = segment
        self.mastery = mastery
        self.displayWords = Self.displayWords(of: segment.text)
    }

    /// Las palabras de `text` en el mismo orden e índice que `TextNormalization.words(in:)`.
    static func displayWords(of text: String) -> [String] {
        var words: [String] = []
        for token in text.split(whereSeparator: \.isWhitespace).map(String.init) {
            if TextNormalization.normalize(token).isEmpty {
                if let last = words.indices.last { words[last] += " " + token }
            } else {
                words.append(token)
            }
        }
        return words
    }

    func word(at index: Int) -> String? {
        displayWords.indices.contains(index) ? displayWords[index] : nil
    }
}

/// Una de «Dónde te trabaste»: la palabra con su oración.
struct SummaryTrouble: Identifiable, Equatable {
    let rank: Int
    let point: TroublePoint
    let sentence: SummarySentence

    var id: Int { rank }
}

/// Una pista de la sesión con la respuesta del usuario a «¿la necesitabas?» (nil: sin responder).
struct SummaryCue: Identifiable, Equatable {
    let event: CueEvent
    let sentence: SummarySentence?
    var answer: CueLabel?

    var id: UUID { event.id }
}

/// El resumen de una sesión terminada (IDEA §4 paso 5): guion coloreado, dónde te trabaste y las pistas para
/// etiquetar. Lee del `EventStore`; las respuestas se guardan con `SessionRecorder.label` (se agregan, gana la última).
@MainActor @Observable
final class SessionSummaryModel {
    enum Phase: Equatable { case loading, failed, empty, ready }

    private(set) var phase: Phase = .loading
    private(set) var scriptTitle = ""
    private(set) var session: Session?
    private(set) var rehearsalNumber = 0
    private(set) var sentences: [SummarySentence] = []
    private(set) var trouble: [SummaryTrouble] = []
    private(set) var cues: [SummaryCue] = []
    private(set) var saveFailed = false

    private let store: any EventStore
    private let scriptID: UUID
    private let sessionID: UUID?
    private let clock: any LabkiaClock
    private var recorder: SessionRecorder?
    private let log = Logger(subsystem: "com.labkia.app", category: "Summary")

    /// `sessionID` nil: la última sesión terminada del guion.
    init(store: any EventStore, scriptID: UUID, sessionID: UUID? = nil, clock: any LabkiaClock = SystemClock()) {
        self.store = store
        self.scriptID = scriptID
        self.sessionID = sessionID
        self.clock = clock
    }

    func load() async {
        do {
            let script = try await store.scripts().first { $0.id == scriptID }
            let sessions = try await store.sessions(scriptID: scriptID).filter { $0.endedAt != nil }
                .sorted { $0.startedAt < $1.startedAt }
            let chosen = sessionID.flatMap { id in sessions.first { $0.id == id } } ?? sessions.last
            guard let script, let chosen else {
                scriptTitle = script?.title ?? ""
                phase = .empty
                return
            }
            let versions = try await store.versions(scriptID: scriptID)
            let segmentsByVersion = Dictionary(versions.map { ($0.id, $0.segments) }, uniquingKeysWith: { a, _ in a })
            let segments = segmentsByVersion[chosen.scriptVersionID]
                ?? segmentsByVersion[script.currentVersionID] ?? []

            var records: [Record] = []
            var history: [SessionCues] = []
            for past in sessions {
                let pastRecords = try await store.records(sessionID: past.id)
                if past.id == chosen.id { records = pastRecords; continue }
                // Solo lo anterior a la sesión elegida: un resumen viejo no cuenta días limpios que vinieron después.
                guard past.startedAt < chosen.startedAt else { continue }
                history.append(SessionCues(session: past, cues: Self.cueEvents(in: pastRecords)))
            }
            let current = SessionCues(session: chosen, cues: Self.cueEvents(in: records).sorted { $0.t < $1.t })
            let result = SessionSummary.build(session: current, history: history, segments: segments,
                                              segmentsByVersion: segmentsByVersion)

            let masteryByIndex = Dictionary(result.segments.map { ($0.segmentIndex, $0.mastery) },
                                            uniquingKeysWith: { a, _ in a })
            let built = segments.map { SummarySentence(segment: $0, mastery: masteryByIndex[$0.index] ?? .casi) }
            let byIndex = Dictionary(built.map { ($0.segment.index, $0) }, uniquingKeysWith: { a, _ in a })

            scriptTitle = script.title
            session = chosen
            rehearsalNumber = (sessions.firstIndex { $0.id == chosen.id } ?? 0) + 1
            sentences = built
            trouble = result.topTrouble.enumerated().compactMap { offset, point in
                byIndex[point.segmentIndex].map { SummaryTrouble(rank: offset + 1, point: point, sentence: $0) }
            }
            cues = current.cues.map { event in
                SummaryCue(event: event, sentence: byIndex[event.segmentIndex], answer: Self.userAnswer(event.id, records))
            }
            recorder = SessionRecorder(store: store, clock: clock, session: chosen)
            phase = .ready
        } catch {
            log.error("load: \(error.localizedDescription)")
            phase = .failed
        }
    }

    /// Guarda «¿la necesitabas?»: sí → necesaria, no → sobraba. Se puede cambiar; vale la última respuesta.
    func answer(_ cueID: UUID, needed: Bool) async {
        guard let recorder, let index = cues.firstIndex(where: { $0.id == cueID }) else { return }
        let label: CueLabel = needed ? .necesaria : .sobraba
        let previous = cues[index].answer
        guard previous != label else { return }
        cues[index].answer = label
        saveFailed = false
        do {
            try await recorder.label(event: cueID, as: label)
        } catch {
            log.error("label: \(error.localizedDescription)")
            if let again = cues.firstIndex(where: { $0.id == cueID }) { cues[again].answer = previous }
            saveFailed = true
        }
    }

    private static func cueEvents(in records: [Record]) -> [CueEvent] {
        records.compactMap { if case .cueEvent(let event) = $0 { event } else { nil } }
    }

    /// Solo la respuesta del usuario: la etiqueta implícita no cuenta como «ya respondida».
    private static func userAnswer(_ eventID: UUID, _ records: [Record]) -> CueLabel? {
        records.compactMap { record -> CueLabelEvent? in
            if case .cueLabel(let label) = record, label.cueEventID == eventID, label.source == .usuario { label } else { nil }
        }.last?.label
    }
}
