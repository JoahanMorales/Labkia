import AVFoundation
import Foundation
import LabkiaCore
import Observation
import os

/// Un guion con lo que muestra la lista: su versión actual, su preparación y su último ensayo.
struct ScriptItem: Identifiable, Equatable {
    var script: Script
    var version: ScriptVersion
    /// Fracción de oraciones dominadas (0–1) según `InsightsEngine`; nil si aún no hay un ensayo completo.
    var readiness: Double?
    var sessionCount: Int
    /// Duración del último ensayo terminado, en segundos.
    var lastDuration: TimeInterval?

    var id: UUID { script.id }
}

/// Estado del audio de las pistas de un guion (IDEA §4 paso 1: «Pistas listas»).
enum CueAudioState: Equatable {
    case idle
    case generating(done: Int, total: Int)
    case ready
    case failed
}

/// Los guiones del usuario: guardar crea una versión nueva (las oraciones que no cambian conservan su `stableID` y su
/// historial) y pregenera el audio de las pistas, oración por oración, para que nunca se sintetice durante el ensayo.
@MainActor @Observable
final class ScriptLibrary {
    private(set) var items: [ScriptItem] = []
    private(set) var loaded = false
    private(set) var loadFailed = false
    private(set) var cueAudio: [UUID: CueAudioState] = [:]

    private let store: any EventStore
    /// El mismo store para el ensayo (LBK-019): la sesión se guarda junto a sus guiones.
    var eventStore: any EventStore { store }
    private let speaker: any CueSpeaking
    private let now: @Sendable () -> Date
    private let log = Logger(subsystem: "com.labkia.app", category: "ScriptLibrary")

    init(store: any EventStore, speaker: any CueSpeaking, now: @escaping @Sendable () -> Date = Date.init) {
        self.store = store
        self.speaker = speaker
        self.now = now
    }

    /// La biblioteca de la app: el store de SwiftData y la voz de las pistas.
    static func live() -> ScriptLibrary {
        do {
            let container = try LabkiaStorage.container(inMemory: ScriptLibrarySeed.isRequested)
            let library = ScriptLibrary(store: SwiftDataEventStore(modelContainer: container),
                                        speaker: SynthesizedCueSpeaker(engine: AVAudioEngine(),
                                                                       directory: LabkiaStorage.cueAudioDirectory))
            return library
        } catch {
            Logger(subsystem: "com.labkia.app", category: "ScriptLibrary").error("store: \(error.localizedDescription)")
            let library = ScriptLibrary(store: InMemoryEventStore(), speaker: SilentSpeaker())
            library.loadFailed = true
            return library
        }
    }

    // MARK: Leer

    func load() async {
        if ScriptLibrarySeed.isRequested, !loaded { await ScriptLibrarySeed.seed(into: self) }
        do {
            var result: [ScriptItem] = []
            for script in try await store.scripts() {
                guard let version = try await store.versions(scriptID: script.id)
                    .first(where: { $0.id == script.currentVersionID }) else { continue }
                result.append(try await item(for: script, version: version))
            }
            items = result.sorted(by: Self.order)
            loadFailed = false
        } catch {
            log.error("load: \(error.localizedDescription)")
            loadFailed = true
        }
        loaded = true
    }

    /// Primero los que tienen fecha (la más cercana arriba), luego los demás por fecha de creación.
    private static func order(_ a: ScriptItem, _ b: ScriptItem) -> Bool {
        switch (a.script.presentationDate, b.script.presentationDate) {
        case let (x?, y?): x < y
        case (.some, nil): true
        case (nil, .some): false
        case (nil, nil): a.script.createdAt > b.script.createdAt
        }
    }

    /// El guion con fecha más próxima que aún no pasa.
    func nextPresentation(today: Date) -> ScriptItem? {
        let start = Calendar.current.startOfDay(for: today)
        return items.first { ($0.script.presentationDate ?? .distantPast) >= start }
    }

    private func item(for script: Script, version: ScriptVersion) async throws -> ScriptItem {
        let sessions = try await store.sessions(scriptID: script.id)
        var withCues: [SessionCues] = []
        for session in sessions {
            let cues = try await store.records(sessionID: session.id).compactMap { record -> CueEvent? in
                if case .cueEvent(let cue) = record { cue } else { nil }
            }
            withCues.append(SessionCues(session: session, cues: cues))
        }
        let report = InsightsEngine.analyze(scriptID: script.id, segments: version.segments, sessions: withCues,
                                            today: now(), presentationDate: script.presentationDate)
        let finished = sessions.filter { $0.mode != .demostracion && $0.endedAt != nil }
            .max { $0.startedAt < $1.startedAt }
        return ScriptItem(script: script, version: version,
                          readiness: report.insights.readiness?.masteredFraction,
                          sessionCount: sessions.filter { $0.mode != .demostracion }.count,
                          lastDuration: finished.flatMap { s in s.endedAt.map { $0.timeIntervalSince(s.startedAt) } })
    }

    // MARK: Guardar

    /// Guarda un guion nuevo o una versión nueva de uno existente. Devuelve nil si el texto no tiene oraciones.
    @discardableResult
    func save(title: String, text: String, presentationDate: Date?, editing existing: Script?) async throws -> ScriptItem? {
        let segments = ScriptSegmenter.segment(text)
        guard !segments.isEmpty else { return nil }
        let date = now()
        let scriptID = existing?.id ?? UUID()
        var generator = SystemRandomNumberGenerator()
        let version = ScriptVersion(id: RecordID.make(at: date, using: &generator), scriptID: scriptID, text: text,
                                    segments: segments, createdAt: date)
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let script = Script(id: scriptID, title: cleanTitle.isEmpty ? Self.defaultTitle(for: segments) : cleanTitle,
                            createdAt: existing?.createdAt ?? date, presentationDate: presentationDate,
                            currentVersionID: version.id)
        try await store.append(.scriptVersion(version))
        try await store.upsert(script)
        let item = try await item(for: script, version: version)
        items.removeAll { $0.id == script.id }
        items.append(item)
        items.sort(by: Self.order)
        // Una oración editada cambia de id: su grabación con la voz del usuario ya no corresponde a nada (LBK-066).
        if loaded, !loadFailed {
            RecordedVoiceStore().prune(keeping: Set(items.flatMap { $0.version.segments.map(\.stableID) }))
        }
        return item
    }

    /// Sin título: las primeras palabras de la primera oración.
    static func defaultTitle(for segments: [Segment]) -> String {
        let words = segments.first?.text.split(separator: " ").prefix(4).joined(separator: " ") ?? ""
        return words.trimmingCharacters(in: .punctuationCharacters)
    }

    // MARK: Pistas

    /// Pregenera el audio de las pistas. Las oraciones que ya tenían audio no se regeneran (LBK-015).
    func prepareCues(for item: ScriptItem) async {
        if case .generating = cueAudio[item.id] { return }
        let requests = CueBuilder.build(segments: item.version.segments)
        cueAudio[item.id] = .generating(done: 0, total: requests.count)
        do {
            for (index, request) in requests.enumerated() {
                _ = try await speaker.prepare([request])
                cueAudio[item.id] = .generating(done: index + 1, total: requests.count)
            }
            cueAudio[item.id] = .ready
        } catch {
            log.error("pistas: \(error.localizedDescription)")
            cueAudio[item.id] = .failed
        }
    }

    func cueState(for id: UUID) -> CueAudioState { cueAudio[id] ?? .idle }
}

/// Voz vacía para cuando no se pudo abrir el store (la app sigue sin pistas en lugar de cerrarse).
private struct SilentSpeaker: CueSpeaking {
    func prepare(_ requests: [CueAudioRequest]) async throws -> [SegmentAudio] { [] }
    func play(_ cue: Cue) async {}
    func cancel() async {}
}
