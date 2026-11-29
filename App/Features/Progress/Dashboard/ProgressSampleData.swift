#if DEBUG
import Foundation
import LabkiaCore

/// Solo Debug: el pitch de Fixtures con cuatro ensayos de muestra (trabas en «al oído» y al entrar a Precios que van
/// bajando), para capturas y vistas previas del tablero. Nunca toca el store real: se usa con `InMemoryEventStore`.
enum ProgressSampleData {
    static func seed(into store: any EventStore, now: Date = Date()) async throws {
        guard let url = Bundle.main.url(forResource: "pitch-labkia", withExtension: "txt") else { return }
        let text = try String(contentsOf: url, encoding: .utf8)
        let segments = ScriptSegmenter.segment(text)
        guard segments.count > 14 else { return }
        var generator = SystemRandomNumberGenerator()
        func id(_ date: Date) -> UUID { RecordID.make(at: date, using: &generator) }

        let scriptID = UUID()
        let version = ScriptVersion(id: id(now.addingTimeInterval(-6 * 86_400)), scriptID: scriptID, text: text,
                                    segments: segments, createdAt: now.addingTimeInterval(-6 * 86_400))
        try await store.append(.scriptVersion(version))
        try await store.upsert(Script(id: scriptID, title: "Pitch de Labkia", createdAt: version.createdAt,
                                      presentationDate: Calendar.current.date(byAdding: .day, value: 5, to: now),
                                      currentVersionID: version.id))

        // (días atrás, trabas: (oración, palabra, escalón)), del más viejo al más nuevo.
        let plan: [(Double, [(Int, Int, CueLevel)])] = [
            (4, [(6, 10, .media), (6, 10, .corta), (14, 0, .media), (2, 4, .corta), (9, 3, .corta), (14, 0, .corta)]),
            (3, [(6, 10, .media), (14, 0, .corta), (11, 7, .corta), (14, 0, .corta)]),
            (2, [(6, 10, .corta), (14, 0, .corta), (14, 0, .corta)]),
            (1, [(14, 0, .corta), (17, 2, .corta)]),
        ]
        for (index, entry) in plan.enumerated() {
            let start = now.addingTimeInterval(-entry.0 * 86_400)
            let session = Session(id: id(start), scriptID: scriptID, scriptVersionID: version.id,
                                  mode: index == plan.count - 1 ? .ensayoGeneral : .ensayo, startedAt: start,
                                  timeZoneID: TimeZone.current.identifier, endedAt: start.addingTimeInterval(161),
                                  status: .completa, wordsPerMinute: 128, fillerCount: 6 - index, completion: 1)
            try await store.upsert(session)
            for (n, cue) in entry.1.enumerated() {
                let segment = segments[cue.0]
                try await store.append(.cueEvent(CueEvent(id: id(start.addingTimeInterval(Double(10 + n))), sessionID: session.id,
                                                          t: Double(20 + n * 15), segmentStableID: segment.stableID,
                                                          segmentIndex: cue.0, wordIndex: cue.1, trigger: .silencio,
                                                          silenceBefore: 1.2, maxLevel: cue.2, resumed: true,
                                                          secondsToResume: cue.2 == .media ? 2.4 : 1.1)))
            }
        }
    }
}
#endif
