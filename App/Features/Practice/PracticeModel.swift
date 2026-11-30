import Foundation
import LabkiaCore
import Observation
import os

/// Paso 6 (IDEA §4): el calentamiento del día, «Solo mis trabas» y, si el guion tiene fecha, el plan de hoy. Los planes
/// los arma `PracticePlanner` (LBK-023) con los puntos de traba de `InsightsEngine` y el resumen del último ensayo
/// completo (`SessionSummary`). Las demostraciones no cuentan.
@MainActor @Observable
final class PracticeModel {
    private(set) var script: Script?
    private(set) var version: ScriptVersion?
    private(set) var warmup: PracticePlan?
    private(set) var hard: PracticePlan?
    private(set) var today: PracticePlan?
    private(set) var daysLeft: Int?
    private(set) var sessionCount = 0
    private(set) var loaded = false
    private(set) var failed = false

    private let store: any EventStore
    private let scriptID: UUID?
    private let now: @Sendable () -> Date
    private let log = Logger(subsystem: "com.labkia.app", category: "Practice")

    init(store: any EventStore, scriptID: UUID? = nil, now: @escaping @Sendable () -> Date = Date.init) {
        self.store = store
        self.scriptID = scriptID
        self.now = now
    }

    var hasData: Bool { sessionCount > 0 }

    func load() async {
        do {
            try await build()
            failed = false
        } catch {
            log.error("load: \(error.localizedDescription)")
            failed = true
        }
        loaded = true
    }

    private func build() async throws {
        let scripts = try await store.scripts()
        let chosen = scripts.first { $0.id == scriptID } ?? scripts.min { a, b in
            switch (a.presentationDate, b.presentationDate) {
            case let (x?, y?): x < y
            case (.some, nil): true
            case (nil, .some): false
            case (nil, nil): a.createdAt > b.createdAt
            }
        }
        guard let chosen else { script = nil; version = nil; sessionCount = 0; return }
        let versions = try await store.versions(scriptID: chosen.id)
        guard let current = versions.first(where: { $0.id == chosen.currentVersionID }) else { return }
        var sessions: [SessionCues] = []
        for session in try await store.sessions(scriptID: chosen.id) where session.mode != .demostracion {
            let cues = try await store.records(sessionID: session.id).compactMap { record -> CueEvent? in
                if case .cueEvent(let cue) = record { cue } else { nil }
            }
            sessions.append(SessionCues(session: session, cues: cues))
        }
        sessions.sort { $0.session.startedAt < $1.session.startedAt }

        let today = now()
        let report = InsightsEngine.analyze(scriptID: chosen.id, segments: current.segments, sessions: sessions,
                                            today: today, presentationDate: chosen.presentationDate)
        let full = sessions.filter { $0.session.mode == .ensayo || $0.session.mode == .ensayoGeneral }
        let summary = full.last.map { last in
            SessionSummary.build(session: last, history: Array(full.dropLast()), segments: current.segments,
                                 segmentsByVersion: Dictionary(versions.map { ($0.id, $0.segments) },
                                                               uniquingKeysWith: { first, _ in first }))
        }
        let spots = report.insights.troubleSpots
        func plan(_ kind: PracticeKind) -> PracticePlan {
            PracticePlanner.plan(kind: kind, segments: current.segments, summary: summary, spots: spots, today: today,
                                 presentationDate: chosen.presentationDate, timeZone: TimeZone.current.identifier)
        }
        script = chosen
        version = current
        sessionCount = sessions.count
        warmup = plan(.calentamiento)
        hard = plan(.loDificil)
        self.today = chosen.presentationDate == nil ? nil : plan(.haciaLaFecha)
        daysLeft = chosen.presentationDate.map { date in
            Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: today),
                                            to: Calendar.current.startOfDay(for: date)).day ?? 0
        }
    }

    // MARK: Para la pantalla

    func request(for plan: PracticePlan) -> RehearsalRequest? {
        guard let script, let version else { return nil }
        return PracticeLaunch.request(for: plan, scriptID: script.id, version: version)
    }

    /// Ensayar un solo momento: esa oración con la anterior.
    func request(for item: PracticeItem) -> RehearsalRequest? {
        request(for: PracticePlan(id: UUID(), kind: .loDificil, items: [item], reason: ""))
    }

    func segment(_ index: Int) -> Segment? { version?.segments.first { $0.index == index } }

    /// Unas palabras del punto (desde la palabra de la traba, o el inicio de la oración).
    func excerpt(_ item: PracticeItem, count: Int = 4) -> String {
        guard let segment = segment(item.segmentIndex) else { return "" }
        let tokens = segment.text.split(separator: " ")
        return tokens.dropFirst(item.wordIndex ?? 0).prefix(count).joined(separator: " ")
    }
}
