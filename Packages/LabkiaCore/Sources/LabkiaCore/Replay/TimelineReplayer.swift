import Foundation

/// Una traba con pista que dio el motor al reproducir (solo el primer escalón de cada traba).
public struct ReplayedCue: Sendable, Equatable {
    public var t: Double
    public var segment: Int
    public var word: Int
    public var level: CueLevel
    public var trigger: CueTrigger
    /// Silencio medido (o segundos de atasco) cuando dio la pista.
    public var afterSilence: Double
    public var anticipated: Bool
}

/// Las métricas de IDEA §5.3 para una línea de tiempo.
public struct TimelineMetrics: Sendable, Equatable {
    public var expected: Int
    /// Pistas que el motor dio y la línea no esperaba.
    public var extraCues: Int
    /// Trabas esperadas sin pista.
    public var missedCues: Int
    /// Promedio de (silencio al dar la pista − silencio esperado) en las que coinciden; nil si ninguna coincide.
    public var meanDelay: Double?
}

public struct ReplayResult: Sendable, Equatable {
    public var cues: [ReplayedCue]
    public var metrics: TimelineMetrics
    /// Dónde terminó el puntero.
    public var finalAlignment: AlignmentState
}

/// Reproduce una `Timeline` por `RehearsalEngine` sin micrófono, sin simulador y sin red (IDEA §3, §5.3).
///
/// - Si la línea trae `history`, la suma a una capa 2 (`TroubleMap`) antes de empezar y el motor usa sus priors.
/// - Cuenta como traba la primera pista de cada una (las subidas de escalón no son trabas nuevas).
/// - Compara con `expected` por oración, palabra, escalón y disparador: lo que sobra son pistas de sobra; lo que falta,
///   trabas sin pista; el retraso es silencio al dar la pista menos silencio esperado.
/// - Es determinista: la misma línea da siempre el mismo resultado.
public enum TimelineReplayer {
    public static func replay(_ timeline: Timeline, segments: [Segment], config: DetectorConfig = .v0,
                              recorder: SessionRecorder? = nil) async throws -> ReplayResult {
        let priors = priorProvider(for: timeline, segments: segments, config: config)
        let engine = RehearsalEngine(segments: segments, speaker: SilentSpeaker(), recorder: recorder, config: config,
                                     priors: priors)
        var cues: [ReplayedCue] = []
        for event in timeline.events {
            let outputs: [EngineOutput]
            switch event {
            case .level(let frame): outputs = try await engine.process(frame)
            case .word(let word): outputs = try await engine.process(word)
            }
            for case .cue(let cue, let decision) in outputs {
                guard let trigger = decision.trigger else { continue }   // subida de escalón, no traba nueva
                cues.append(ReplayedCue(t: decision.t, segment: cue.segmentIndex, word: cue.startWord, level: cue.level,
                                        trigger: trigger,
                                        afterSilence: trigger == .atasco ? decision.threshold : decision.measuredSilence,
                                        anticipated: cue.anticipated))
            }
        }
        if let last = timeline.events.last { try await engine.finish(at: last.t) }
        return ReplayResult(cues: cues, metrics: metrics(cues, expected: timeline.expected),
                            finalAlignment: await engine.alignment)
    }

    static func metrics(_ cues: [ReplayedCue], expected: [ExpectedCue]) -> TimelineMetrics {
        var remaining = cues
        var delays: [Double] = []
        var missed = 0
        for want in expected {
            if let i = remaining.firstIndex(where: {
                $0.segment == want.segment && $0.word == want.word && $0.level == want.level && $0.trigger == want.trigger
            }) {
                delays.append(remaining[i].afterSilence - want.afterSilence)
                remaining.remove(at: i)
            } else {
                missed += 1
            }
        }
        return TimelineMetrics(expected: expected.count, extraCues: remaining.count, missedCues: missed,
                               meanDelay: delays.isEmpty ? nil : delays.reduce(0, +) / Double(delays.count))
    }

    /// La capa 2 construida con el historial de la línea (cada sesión previa cubrió todo el guion).
    static func priorProvider(for timeline: Timeline, segments: [Segment],
                              config: DetectorConfig) -> @Sendable (String, Int) -> PositionPrior {
        guard let history = timeline.history, !history.isEmpty else { return { _, _ in .neutral } }
        let scriptID = UUID(uuidString: "00000000-0000-7000-8000-000000000000")!
        let covered = Set(segments.map(\.stableID))
        let base = Date(timeIntervalSince1970: 1_798_000_000)
        var map = TroubleMap(config: config)
        for (n, past) in history.sorted(by: { $0.daysAgo > $1.daysAgo }).enumerated() {
            let session = Session(id: UUID(uuidString: String(format: "00000000-0000-7000-8000-%012d", n + 1))!,
                                  scriptID: scriptID, scriptVersionID: scriptID,
                                  startedAt: base.addingTimeInterval(-Double(past.daysAgo) * 86_400),
                                  timeZoneID: "America/Mexico_City", status: .completa)
            let events = past.cues.compactMap { cue -> CueEvent? in
                guard segments.indices.contains(cue.segment) else { return nil }
                return CueEvent(id: UUID(), sessionID: session.id, t: 0, segmentStableID: segments[cue.segment].stableID,
                                segmentIndex: cue.segment, wordIndex: cue.word, trigger: cue.trigger,
                                silenceBefore: cue.afterSilence, maxLevel: cue.level, resumed: true, secondsToResume: 1)
            }
            map.update(session: session, cues: events, scriptID: scriptID, covered: covered)
        }
        return map.provider(scriptID: scriptID)
    }
}

/// Voz de pistas que no suena (reproducción sin audio).
struct SilentSpeaker: CueSpeaking {
    func prepare(_ requests: [CueAudioRequest]) async throws -> [SegmentAudio] { [] }
    func play(_ cue: Cue) async {}
    func cancel() async {}
}
