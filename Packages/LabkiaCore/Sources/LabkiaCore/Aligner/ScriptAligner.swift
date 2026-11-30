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
/// - Ordena por `spokenAt`, no por llegada: si llega una palabra dicha antes que otras ya procesadas (o una
///   corrección), vuelve al estado previo a ella y reprocesa en orden (memoria de las últimas 64 palabras).
/// - Repetir lo que acabas de decir ("vamos a hablar… vamos a hablar") no mueve el puntero: sigue la frase
///   repetida y cuenta cada palabra como atasco hasta alcanzar donde ibas.
/// - Palabras opacas (LBK-059): siglas ("LFPDPPCD"), números ("1,250") y lo que va entre paréntesis. El reconocedor
///   las deletrea, parte o cambia; mientras el puntero está en una, lo que no coincide con el guion se escucha sin
///   contarlo como muletilla ni repetición (una muletilla de verdad, "eeeh", sí cuenta), y el contexto de un salto
///   mira a través de ella: lo que sigue a la sigla avanza el puntero aunque sean palabras cortas.
/// - Saltarse palabras con una sola coincidencia no vale si la palabra es vacía ("como", "para", "cada"): esas
///   necesitan contexto, porque se repiten por todo el guion.
public struct ScriptAligner: Sendable {
    struct Location: Sendable { let segment: Int; let word: Int }

    private let segments: [Segment]
    private let config: DetectorConfig
    private let script: [String]
    private let locations: [Location]
    private let segmentStart: [Int]
    /// Por palabra del guion: si es opaca (sigla, número o dentro de un paréntesis).
    private let opaque: [Bool]
    /// Lo que cambia al procesar cada palabra; se guarda una copia antes de cada una para poder reordenar.
    struct Core: Sendable {
        var pointer: Int
        var lastAdvanceAt: Double?
        var recent: [String] = []
        var fillers = 0
        var confidence = 0.0
        var pendingFragment: String?
        var replayCursor: Int?
        var previousToken: String?
    }

    struct Processed: Sendable {
        let spokenAt: Double
        let key: Int
        let tokens: [String]
        let before: Core
    }

    private var core: Core
    private var history: [Processed] = []
    private var seen: [Int: String] = [:]
    static let historyLimit = 64

    public private(set) var state = AlignmentState()

    /// Muletillas que no son palabras del guion (si la palabra sí es la que sigue en el guion, cuenta como guion).
    static let fillerWords: Set<String> = ["este", "pues", "bueno", "osea", "digamos", "eh", "em", "mmm", "ah", "ajá", "aja"]

    public init(segments: [Segment], config: DetectorConfig = .v0, startingAt segmentIndex: Int = 0) {
        self.segments = segments
        self.config = config
        var script: [String] = []
        var locations: [Location] = []
        var starts: [Int] = []
        var opaque: [Bool] = []
        for segment in segments {
            starts.append(script.count)
            for (w, word) in segment.words.enumerated() {
                script.append(word)
                locations.append(Location(segment: segment.index, word: w))
            }
            opaque += Self.opaqueWords(of: segment)
        }
        self.opaque = opaque
        starts.append(script.count)
        self.script = script
        self.locations = locations
        segmentStart = starts
        core = Core(pointer: starts[min(max(0, segmentIndex), segments.count)])
        refreshState()
    }

    @discardableResult
    public mutating func advance(with word: RecognizedWord) -> AlignmentState {
        let tokens = word.text.split(whereSeparator: \.isWhitespace).map { TextNormalization.normalize(String($0)) }
            .filter { !$0.isEmpty }
        let key = Int((word.spokenAt * 1000).rounded())
        let joined = tokens.joined(separator: " ")
        guard !tokens.isEmpty, seen[key] != joined else { return state }
        seen[key] = joined

        // Dónde va esta palabra en el orden por spokenAt: al final (lo normal), o antes de otras ya procesadas.
        let correctionAt = history.firstIndex { $0.key == key }
        let insertAt = correctionAt ?? history.firstIndex { $0.spokenAt > word.spokenAt }
        if let index = insertAt {
            var replay = Array(history[index...])
            core = replay[0].before
            history.removeSubrange(index...)
            if correctionAt != nil { replay.removeFirst() }
            let entries = (replay.map { ($0.spokenAt, $0.key, $0.tokens) } + [(word.spokenAt, key, tokens)])
                .sorted { $0.0 < $1.0 }
            for entry in entries { apply(entry.2, spokenAt: entry.0, key: entry.1) }
        } else {
            apply(tokens, spokenAt: word.spokenAt, key: key)
        }
        refreshState()
        return state
    }

    private mutating func apply(_ tokens: [String], spokenAt: Double, key: Int) {
        history.append(Processed(spokenAt: spokenAt, key: key, tokens: tokens, before: core))
        if history.count > Self.historyLimit { history.removeFirst(history.count - Self.historyLimit) }
        for token in tokens { process(token, at: spokenAt) }
    }

    /// El estado en el instante `now` (segundos de la sesión): actualiza cuánto lleva sin avanzar.
    public func state(at now: Double) -> AlignmentState {
        var current = state
        current.secondsWithoutAdvance = core.lastAdvanceAt.map { max(0, now - $0) } ?? 0
        return current
    }

    private mutating func process(_ token: String, at spokenAt: Double) {
        defer { core.previousToken = token }
        guard core.pointer < script.count else { return }
        // 1) La palabra que sigue en el guion siempre gana.
        if Self.similar(script[core.pointer], token) {
            advance(to: core.pointer, score: contextScore(before: core.pointer) + 1, token: token, at: spokenAt)
            return
        }
        // 2) Repitiendo lo que ya dijo: sigue la repetición sin mover el puntero.
        if let cursor = core.replayCursor, cursor < core.pointer, Self.similar(script[cursor], token) {
            core.replayCursor = cursor + 1 < core.pointer ? cursor + 1 : nil
            core.fillers += 1
            return
        }
        core.replayCursor = nil
        // 3) Más adelante en la ventana (palabra cambiada, omitida, o salto con contexto).
        var matched = match(token)
        if matched == nil, let fragment = core.pendingFragment { matched = match(fragment + token) }
        if let j = matched {
            advance(to: j.index, score: j.score, token: token, at: spokenAt)
        } else if isFiller(token) {
            core.fillers += 1
        } else if opaque[core.pointer] {
            // En una sigla, número o paréntesis: lo que no coincide es la palabra dicha de otro modo. No es
            // muletilla ni repetición, y no entra al contexto (no borra las palabras de antes de la sigla).
            // Se guarda como pedazo por si el reconocedor la partió ("lf pdp" → "lfpdp…"); de dos en dos, como en
            // el resto del alineador (el exportador de LBK-035 cuenta con eso).
            core.pendingFragment = token
        } else if isRepetition(token) {
            core.fillers += 1
        } else if let k = recentlySaid(token) {
            // 4) Empieza a repetir una frase que ya dijo.
            core.replayCursor = k + 1 < core.pointer ? k + 1 : nil
            core.fillers += 1
        } else {
            core.pendingFragment = token
            remember(token)
        }
    }

    private mutating func advance(to index: Int, score: Int, token: String, at spokenAt: Double) {
        core.pointer = index + 1
        core.lastAdvanceAt = spokenAt
        core.fillers = 0
        core.pendingFragment = nil
        core.replayCursor = nil
        core.confidence = min(1, Double(score) / 2)
        remember(token)
    }

    /// La posición más reciente, entre las últimas palabras ya dichas, que coincide con `token`.
    private func recentlySaid(_ token: String) -> Int? {
        let floor = max(0, core.pointer - 12)
        guard floor < core.pointer else { return nil }
        return (floor..<core.pointer).reversed().first { Self.similar(script[$0], token) }
    }

    private mutating func remember(_ token: String) {
        core.recent.append(token)
        if core.recent.count > config.alignerRecentWordsMax {
            core.recent.removeFirst(core.recent.count - config.alignerRecentWordsMax)
        }
    }

    /// La mejor posición para `token` dentro de la ventana permitida, con su puntaje de contexto.
    private func match(_ token: String) -> (index: Int, score: Int)? {
        let pointer = core.pointer
        let current = locations[pointer].segment
        let lastSegment = min(current + config.alignerMaxJumpSentences, segments.count - 1)
        let end = min(pointer + config.alignerLookaheadWords, segmentStart[lastSegment + 1])
        guard pointer < end else { return nil }
        if Self.similar(script[pointer], token) { return (pointer, contextScore(before: pointer) + 1) }
        var best: (index: Int, score: Int)?
        for j in (pointer + 1)..<end where Self.similar(script[j], token) {
            let distance = j - pointer
            let score = contextScore(before: j, strict: distance > 3) + 1
            let single = token.count >= 4 && !Self.functionWords.contains(script[j])
            let acceptable = distance <= 3 ? (single || score >= 2) : score >= 2
            if acceptable, score > (best?.score ?? 0) { best = (j, score) }
        }
        return best
    }

    /// Cuántas palabras recientes coinciden, en orden y hacia atrás, con las del guion justo antes de `j`.
    /// Solo cuentan palabras de 3 letras o más ("tu", "y", "a" aparecen en todas partes) y cada coincidencia debe
    /// estar a lo mucho a 2 posiciones de donde se espera: así una palabra suelta lejana no confirma un salto.
    /// Las palabras opacas justo antes de donde se espera se pasan de largo: tras una sigla, el contexto es lo
    /// dicho antes de ella.
    /// `strict` (saltos de más de 3 palabras): la cadena empieza en lo último dicho; si las dos palabras más
    /// recientes no coinciden, una más vieja no confirma nada (un "procesos" de hace 5 palabras no lleva al
    /// "proceso de" de la oración siguiente). Ahí una palabra corta que no coincide también es fallo, para que no
    /// importe el largo de lo dicho fuera del guion (el exportador de LBK-035 lo cambia por una marca de 3 letras y
    /// el alineador debe decidir igual). Sin `strict` (saltos cortos), lo no coincidente no cuesta nada: tras un
    /// apellido que el reconocedor destroza, "y la ley" sigue confirmado por lo dicho antes.
    private func contextScore(before j: Int, strict: Bool = false) -> Int {
        var score = 0
        var misses = 0
        var k = j - 1
        let floor = max(0, j - config.alignerRecentWordsMax - 2)
        while k >= 0, opaque[k] { k -= 1 }
        let opaqueSkipped = j - 1 - k
        let floorBelow = max(0, floor - opaqueSkipped)
        for token in core.recent.reversed() where strict || token.count >= 3 {
            guard k >= floorBelow, !strict || score > 0 || misses < 2 else { break }
            var search = k
            let nearest = max(floorBelow, k - 2)
            while search >= nearest, !Self.similar(script[search], token) { search -= 1 }
            if search < nearest {
                misses += 1
            } else if token.count >= 3 {
                score += 1
                k = search - 1
            }
        }
        return score
    }

    private func isFiller(_ token: String) -> Bool {
        if Self.fillerWords.contains(token) { return true }
        if token == "sea", core.previousToken == "o" { return true }   // "o sea"
        let collapsed = token.reduce(into: "") { if $0.last != $1 { $0.append($1) } }
        return ["eh", "e", "em", "m", "ah", "a", "hm", "mh", "uh"].contains(collapsed) && token.count >= 2
    }

    /// Palabras vacías de 4 letras o más: están por todo el guion, así que una sola no confirma un salto.
    static let functionWords: Set<String> = [
        "para", "como", "cada", "pero", "porque", "donde", "cuando", "desde", "hasta", "entre", "sobre", "hacia",
        "segun", "sino", "esta", "estas", "esto", "estos", "este", "esos", "esas", "todo", "todos", "toda", "todas",
        "unos", "unas", "nuestro", "nuestra", "nuestros", "nuestras", "tambien", "solo", "mientras", "durante",
    ]

    /// Por palabra de `segment.words`: si es una sigla (2 o más letras, todas mayúsculas), lleva un número o va entre
    /// paréntesis. Se lee de `segment.text` con la misma regla del segmentador (los tokens que se normalizan vacíos no
    /// son palabras); si no cuadra con `words`, ninguna es opaca.
    static func opaqueWords(of segment: Segment) -> [Bool] {
        var flags: [Bool] = []
        var depth = 0
        for token in segment.text.split(whereSeparator: \.isWhitespace).map(String.init) {
            let opens = token.filter { $0 == "(" }.count, closes = token.filter { $0 == ")" }.count
            let inside = depth > 0 || opens > 0
            depth = max(0, depth + opens - closes)
            guard !TextNormalization.normalize(token).isEmpty else { continue }
            let letters = token.filter(\.isLetter)
            let acronym = letters.count >= 2 && letters.allSatisfy(\.isUppercase)
            flags.append(inside || acronym || token.contains(where: \.isNumber))
        }
        return flags.count == segment.words.count ? flags : Array(repeating: false, count: segment.words.count)
    }

    private func isRepetition(_ token: String) -> Bool {
        core.pointer > 0 && Self.similar(script[core.pointer - 1], token)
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
        let pointer = core.pointer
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
        next.confidence = core.confidence
        next.fillersSinceAdvance = core.fillers
        next.secondsWithoutAdvance = state.secondsWithoutAdvance
        state = next
    }
}
