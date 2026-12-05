#if DEBUG
import Foundation
import LabkiaCore
import SwiftUI

/// Datos de muestra del resumen para capturas y vistas previas (solo Debug): el pitch de Labkia con dos ensayos
/// completos en días anteriores (así hay oraciones dominadas) y el de hoy con trabas y una pista ya respondida.
/// Nunca toca el store real: todo vive en un `InMemoryEventStore`.
enum SummarySeed {
    static let scriptID = UUID(uuidString: "5A5A0000-0000-4000-8000-000000000021")!

    /// Un modelo sobre un store en memoria que se llena antes de leer.
    @MainActor
    static func model(empty: Bool = false) -> SessionSummaryModel {
        let store = SeededStore(empty: empty)
        return SessionSummaryModel(store: store, scriptID: scriptID)
    }

    /// El fin de ensayo con la muestra: el resumen y «Ensayar lo difícil» (LBK-067).
    @MainActor
    static func afterModel() -> AfterRehearsalModel {
        AfterRehearsalModel(store: SeededStore(empty: false), scriptID: scriptID, sessionID: nil)
    }

    static func fill(_ store: some EventStore) async throws {
        let text = Bundle.main.url(forResource: "pitch-labkia", withExtension: "txt")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? fallbackText
        let segments = ScriptSegmenter.segment(text)
        guard segments.count >= 4 else { return }
        let now = Date()
        let versionID = UUID()
        try await store.append(.scriptVersion(ScriptVersion(id: versionID, scriptID: scriptID, text: text,
                                                            segments: segments, createdAt: now.addingTimeInterval(-5 * 86_400))))
        try await store.upsert(Script(id: scriptID, title: "Pitch de Labkia", createdAt: now.addingTimeInterval(-5 * 86_400),
                                      presentationDate: now.addingTimeInterval(5 * 86_400), currentVersionID: versionID))

        let last = segments.count - 1
        let hard = min(6, last), late = min(14, last), mid = min(3, last), other = min(10, last)
        let early = min(1, last), opening = min(2, last), body = min(8, last), lateMid = min(12, last)
        func session(daysAgo: Int) -> Session {
            let start = now.addingTimeInterval(Double(-daysAgo) * 86_400 - 600)
            return Session(id: UUID(), scriptID: scriptID, scriptVersionID: versionID, mode: .ensayo, startedAt: start,
                           timeZoneID: TimeZone.current.identifier, endedAt: start.addingTimeInterval(170),
                           status: .completa, wordsPerMinute: 126, completion: 1)
        }
        func cue(_ s: Session, _ t: Double, _ segment: Int, _ word: Int, _ level: CueLevel, resumeAfter: Double?) -> CueEvent {
            let seg = segments[segment]
            return CueEvent(id: UUID(), sessionID: s.id, t: t, segmentStableID: seg.stableID, segmentIndex: seg.index,
                            wordIndex: min(word, max(0, seg.words.count - 1)), trigger: .silencio, silenceBefore: 1.8,
                            maxLevel: level, resumed: resumeAfter != nil, secondsToResume: resumeAfter)
        }

        for daysAgo in [2, 1] {
            let past = session(daysAgo: daysAgo)
            try await store.upsert(past)
            try await store.append(.cueEvent(cue(past, 40, hard, 2, .media, resumeAfter: 2.5)))
            try await store.append(.cueEvent(cue(past, 95, late, 0, .corta, resumeAfter: 1.2)))
            // Solo un día con traba aquí: aún no suman dos días limpios, así quedan en «casi».
            if daysAgo == 1 {
                try await store.append(.cueEvent(cue(past, 8, early, 1, .corta, resumeAfter: 0.8)))
                try await store.append(.cueEvent(cue(past, 110, lateMid, 2, .corta, resumeAfter: 0.9)))
            }
        }

        let today = session(daysAgo: 0)
        try await store.upsert(today)
        let first = cue(today, 41, hard, 2, .larga, resumeAfter: 3.4)
        let events = [
            first,
            cue(today, 47, hard, 2, .media, resumeAfter: 2.1),
            cue(today, 98, late, 0, .media, resumeAfter: 2.6),
            cue(today, 21, mid, 5, .corta, resumeAfter: 0.6),
            cue(today, 70, other, 1, .corta, resumeAfter: nil),
            cue(today, 14, opening, 3, .corta, resumeAfter: 0.7),
            cue(today, 58, body, 4, .larga, resumeAfter: 1.1),
        ]
        for event in events {
            try await store.append(.cueEvent(event))
            // La etiqueta implícita que deja el grabador al retomar: no cuenta como respuesta del usuario.
            try await store.append(.cueLabel(CueLabelEvent(id: UUID(), cueEventID: event.id, sessionID: today.id,
                                                           source: .implicita, label: .necesaria, createdAt: now)))
        }
        try await store.append(.cueLabel(CueLabelEvent(id: UUID(), cueEventID: first.id, sessionID: today.id,
                                                       source: .usuario, label: .necesaria, createdAt: now)))
    }

    private static let fallbackText = """
    Labkia te ayuda a ensayar tu presentación. Cuando te trabas, te sopla al oído las dos palabras que siguen. \
    Así no lees el guion en el teléfono. Al terminar, ves dónde te trabaste y practicas solo eso.
    """
}

/// Un store en memoria que se llena con la muestra la primera vez que alguien lo lee.
private actor SeededStore: EventStore {
    private let base: any EventStore = InMemoryEventStore()
    private let empty: Bool
    private var filled = false

    init(empty: Bool) { self.empty = empty }

    private func ready() async throws {
        guard !filled else { return }
        filled = true
        if !empty { try await SummarySeed.fill(base) }
    }

    func append(_ record: Record) async throws { try await ready(); try await base.append(record) }
    func upsert(_ script: Script) async throws { try await ready(); try await base.upsert(script) }
    func upsert(_ session: Session) async throws { try await ready(); try await base.upsert(session) }
    func scripts() async throws -> [Script] { try await ready(); return try await base.scripts() }
    func versions(scriptID: UUID) async throws -> [ScriptVersion] { try await ready(); return try await base.versions(scriptID: scriptID) }
    func sessions(scriptID: UUID?) async throws -> [Session] { try await ready(); return try await base.sessions(scriptID: scriptID) }
    func records(sessionID: UUID) async throws -> [Record] { try await ready(); return try await base.records(sessionID: sessionID) }
    func deleteAll() async throws { try await ready(); try await base.deleteAll() }
}

/// Capturas: `-labkiaSummary seeded|empty` muestra el resumen con la muestra o vacío.
struct SummaryDebugScreen: View {
    static var requested: String? { UserDefaults.standard.string(forKey: "labkiaSummary") }

    var body: some View {
        // El botón del estado vacío no abre nada aquí: el ensayo real lo conecta quien presenta el resumen.
        SummaryView(model: SummarySeed.model(empty: Self.requested == "empty"), onRehearse: {})
    }
}
#endif
