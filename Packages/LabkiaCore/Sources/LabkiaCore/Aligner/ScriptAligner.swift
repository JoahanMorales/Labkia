import Foundation

/// Sigue en qué palabra del guion va el usuario (paso 2, IDEA §4 y §5.1).
///
/// - Guion y reconocimiento se comparan normalizados (`TextNormalization`, la misma del segmentador).
/// - Un puntero (siguiente palabra no dicha) solo avanza; nunca más allá de `alignerMaxJumpSentences` oraciones
///   ni de `alignerLookaheadWords` palabras. Saltarse hasta 3 palabras basta con una coincidencia (palabra cambiada
///   u omitida); un salto mayor necesita que las palabras recientes confirmen el contexto.
/// - Coincidencia aproximada: igual, o a una letra de distancia (dos en palabras largas), o prefijo largo.
///   Une dos pedazos cuando el reconocedor parte una palabra ("lab kia" → "labkia").
/// - Muletillas y repeticiones de la última palabra no avanzan, pero se cuentan para el atasco (LBK-029).
/// - Provisionales y finales se unen por `spokenAt`: la misma palabra no cuenta dos veces.
public struct ScriptAligner: Sendable {
    struct Location: Sendable { let segment: Int; let word: Int }

    private let segments: [Segment]
    private let config: DetectorConfig
    private let script: [String]
    private let locations: [Location]
    private let segmentStart: [Int]
    private var pointer: Int
    private var lastAdvanceAt: Double?
    private var recent: [String] = []
    private var seen: [Int: String] = [:]
    private var fillers = 0
    private var confidence = 0.0
    private var pendingFragment: String?

    public private(set) var state = AlignmentState()

    /// Muletillas que no son palabras del guion (si la palabra sí es la que sigue en el guion, cuenta como guion).
    static let fillerWords: Set<String> = ["este", "pues", "bueno", "osea", "digamos", "eh", "em", "mmm", "ah", "ajá", "aja"]

    public init(segments: [Segment], config: DetectorConfig = .v0, startingAt segmentIndex: Int = 0) {
        self.segments = segments
        self.config = config
        var script: [String] = []
        var locations: [Location] = []
        var starts: [Int] = []
        for segment in segments {
            starts.append(script.count)
            for (w, word) in segment.words.enumerated() {
                script.append(word)
                locations.append(Location(segment: segment.index, word: w))
            }
        }
        starts.append(script.count)
        self.script = script
        self.locations = locations
        segmentStart = starts
        pointer = starts[min(max(0, segmentIndex), segments.count)]
        refreshState()
    }

    @discardableResult
    public mutating func advance(with word: RecognizedWord) -> AlignmentState {
        let tokens = word.text.split(whereSeparator: \.isWhitespace).map { TextNormalization.normalize(String($0)) }
            .filter { !$0.isEmpty }
        let key = Int((word.spokenAt * 1000).rounded())
        let joined = tokens.joined(separator: " ")
        guard !tokens.isEmpty, seen[key] != joined else { return state }
        let isCorrection = seen[key] != nil
        seen[key] = joined
        for token in tokens { process(token, at: word.spokenAt, countFillers: !isCorrection) }
        refreshState()
        return state
    }

    /// El estado en el instante `now` (segundos de la sesión): actualiza cuánto lleva sin avanzar.
    public func state(at now: Double) -> AlignmentState {
        var current = state
        current.secondsWithoutAdvance = lastAdvanceAt.map { max(0, now - $0) } ?? 0
        return current
    }

    private mutating func process(_ token: String, at spokenAt: Double, countFillers: Bool) {
        guard pointer < script.count else { return }
        var matched = match(token)
        if matched == nil, let fragment = pendingFragment { matched = match(fragment + token) }
        if let j = matched {
            pointer = j.index + 1
            lastAdvanceAt = spokenAt
            fillers = 0
            pendingFragment = nil
            confidence = min(1, Double(j.score) / 2)
            remember(token)
        } else if isFiller(token) || isRepetition(token) {
            if countFillers { fillers += 1 }
        } else {
            pendingFragment = token
            remember(token)
        }
    }

    private mutating func remember(_ token: String) {
        recent.append(token)
        if recent.count > config.alignerRecentWordsMax { recent.removeFirst(recent.count - config.alignerRecentWordsMax) }
    }

    /// La mejor posición para `token` dentro de la ventana permitida, con su puntaje de contexto.
    private func match(_ token: String) -> (index: Int, score: Int)? {
        let current = locations[pointer].segment
        let lastSegment = min(current + config.alignerMaxJumpSentences, segments.count - 1)
        let end = min(pointer + config.alignerLookaheadWords, segmentStart[lastSegment + 1])
        guard pointer < end else { return nil }
        if Self.similar(script[pointer], token) { return (pointer, contextScore(before: pointer) + 1) }
        var best: (index: Int, score: Int)?
        for j in (pointer + 1)..<end where Self.similar(script[j], token) {
            let score = contextScore(before: j) + 1
            let distance = j - pointer
            let acceptable = distance <= 3 ? (token.count >= 4 || score >= 2) : score >= 2
            if acceptable, score > (best?.score ?? 0) { best = (j, score) }
        }
        return best
    }

    /// Cuántas palabras recientes coinciden, en orden y hacia atrás, con las del guion antes de `j`.
    private func contextScore(before j: Int) -> Int {
        var score = 0
        var k = j - 1
        let floor = max(0, j - config.alignerRecentWordsMax - 2)
        for token in recent.reversed() {
            var search = k
            while search >= floor, !Self.similar(script[search], token) { search -= 1 }
            if search >= floor {
                score += 1
                k = search - 1
            }
            if k < floor { break }
        }
        return score
    }

    private func isFiller(_ token: String) -> Bool {
        if Self.fillerWords.contains(token) { return true }
        let collapsed = token.reduce(into: "") { if $0.last != $1 { $0.append($1) } }
        return ["eh", "e", "em", "m", "ah", "a", "hm", "mh", "uh"].contains(collapsed) && token.count >= 2
    }

    private func isRepetition(_ token: String) -> Bool {
        pointer > 0 && Self.similar(script[pointer - 1], token)
    }

    static func similar(_ a: String, _ b: String) -> Bool {
        if a == b { return true }
        let shorter = min(a.count, b.count)
        guard shorter >= 4 else { return false }
        if shorter >= 5, a.hasPrefix(b) || b.hasPrefix(a) { return true }
        return editDistance(a, b, limit: max(a.count, b.count) >= 8 ? 2 : 1) != nil
    }

    /// Distancia de edición si no pasa de `limit`; nil si pasa.
    static func editDistance(_ a: String, _ b: String, limit: Int) -> Int? {
        let x = Array(a), y = Array(b)
        guard abs(x.count - y.count) <= limit else { return nil }
        var previous = Array(0...y.count)
        for i in 1...max(1, x.count) where !x.isEmpty {
            var current = [i] + Array(repeating: 0, count: y.count)
            var rowMin = current[0]
            for j in 1...max(1, y.count) where !y.isEmpty {
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + (x[i - 1] == y[j - 1] ? 0 : 1))
                rowMin = min(rowMin, current[j])
            }
            if rowMin > limit { return nil }
            previous = current
        }
        let distance = previous[y.count]
        return distance <= limit ? distance : nil
    }

    private mutating func refreshState() {
        var next = AlignmentState()
        if pointer >= script.count {
            let last = segments.last
            next.segmentIndex = last?.index ?? 0
            next.wordIndex = last?.words.count ?? 0
            next.pauseContext = .sentenceEnd
        } else {
            let location = locations[pointer]
            next.segmentIndex = location.segment
            next.wordIndex = location.word
            if location.word == 0 {
                next.pauseContext = .sentenceEnd
            } else if segments[location.segment].pausePoints.contains(location.word - 1) {
                next.pauseContext = .naturalPause
            } else {
                next.pauseContext = .midSentence
            }
        }
        next.confidence = confidence
        next.fillersSinceAdvance = fillers
        next.secondsWithoutAdvance = state.secondsWithoutAdvance
        state = next
    }
}
