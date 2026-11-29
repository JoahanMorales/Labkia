import Foundation

/// Parte un guion en oraciones (`Segment`) para el paso 1 (IDEA §4). Solo Foundation.
///
/// Reglas:
/// - Termina una oración un token que acaba en `.`, `?`, `!` o `…` (ignorando comillas o paréntesis de cierre),
///   salvo abreviaturas (`Sr.`, `Dra.`, `p. ej.`, `núm.`, iniciales de una letra). `etc.` y los puntos
///   suspensivos solo terminan oración si lo siguiente empieza con mayúscula o con `¿`/`¡`.
/// - Una línea en blanco cierra la oración y abre sección; un salto de línea simple es un espacio.
/// - Pausa natural: tras una palabra que acaba en `,`, `;` o `:`, o seguida de un guion largo.
/// - Id estable: huella del texto normalizado más su número de aparición (`docs/data/DATA.md`).
public enum ScriptSegmenter {
    /// Oraciones del texto, en orden, con palabras normalizadas, pausas naturales, inicio de sección e id estable.
    public static func segment(_ text: String) -> [Segment] {
        var segments: [Segment] = []
        var occurrences: [String: Int] = [:]
        for paragraph in paragraphs(of: text) {
            let sentences = sentences(in: paragraph)
            for (position, tokens) in sentences.enumerated() {
                let (words, pausePoints) = wordsAndPauses(tokens)
                let key = words.joined(separator: " ")
                let occurrence = occurrences[key, default: 0]
                occurrences[key] = occurrence + 1
                segments.append(Segment(index: segments.count,
                                        stableID: "\(TextNormalization.stableHash(key))-\(occurrence)",
                                        text: tokens.joined(separator: " "),
                                        words: words,
                                        pausePoints: pausePoints,
                                        isSectionStart: position == 0))
            }
        }
        return segments
    }

    /// Abreviaturas comunes en español (sin el punto, normalizadas) que no cierran oración.
    static let abbreviations: Set<String> = [
        "sr", "sra", "srta", "sres", "dr", "dra", "dres", "lic", "ing", "arq", "prof", "profa", "mtro", "mtra",
        "num", "pag", "pags", "ej", "aprox", "tel", "av", "col", "cap", "vol", "fig", "dept", "depto",
        "admon", "ud", "uds", "vd", "vds", "cia", "gral", "edo", "mex", "ee", "uu", "a.c", "s.a",
    ]

    /// Abreviaturas que también suelen terminar oraciones: cierran solo si sigue una mayúscula.
    static let ambiguousAbbreviations: Set<String> = ["etc"]

    private static func paragraphs(of text: String) -> [[String]] {
        var result: [[String]] = []
        var current: [String] = []
        for line in text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n") {
            let tokens = line.split(whereSeparator: \.isWhitespace).map(String.init)
            if tokens.isEmpty {
                if !current.isEmpty { result.append(current); current = [] }
            } else {
                current += tokens
            }
        }
        if !current.isEmpty { result.append(current) }
        return result
    }

    private static func sentences(in tokens: [String]) -> [[String]] {
        var result: [[String]] = []
        var current: [String] = []
        for (i, token) in tokens.enumerated() {
            current.append(token)
            let next = i + 1 < tokens.count ? tokens[i + 1] : nil
            if endsSentence(token, next: next) {
                result.append(current)
                current = []
            }
        }
        if !current.isEmpty { result.append(current) }
        return result
    }

    private static func endsSentence(_ token: String, next: String?) -> Bool {
        let bare = trimmingClosers(token)
        guard let last = bare.last else { return false }
        if last == "?" || last == "!" { return true }
        let startsNewSentence = next.map(startsWithCapitalOrOpener) ?? true
        if bare.hasSuffix("…") || bare.hasSuffix("...") { return startsNewSentence }
        guard last == "." else { return false }
        let core = bare.dropLast().drop { "¿¡\"'«“‘(".contains($0) }.lowercased()
        let folded = TextNormalization.normalize(String(core))
        if core.count == 1, core.first?.isLetter == true { return false }   // iniciales y "p." de "p. ej."
        if abbreviations.contains(folded) || abbreviations.contains(String(core)) { return false }
        if ambiguousAbbreviations.contains(folded) { return startsNewSentence }
        return true
    }

    private static func trimmingClosers(_ token: String) -> Substring {
        var bare = Substring(token)
        while let last = bare.last, "\"'»”’)]".contains(last) { bare = bare.dropLast() }
        return bare
    }

    private static func startsWithCapitalOrOpener(_ token: String) -> Bool {
        guard let first = token.drop(while: { "\"'«“‘(".contains($0) }).first else { return false }
        return first.isUppercase || first == "¿" || first == "¡"
    }

    private static func wordsAndPauses(_ tokens: [String]) -> ([String], [Int]) {
        var words: [String] = []
        var pauses: [Int] = []
        for token in tokens {
            let word = TextNormalization.normalize(token)
            if word.isEmpty {
                // Un guion largo suelto marca pausa tras la palabra anterior.
                if ["—", "–", "-"].contains(token), let lastIndex = words.indices.last, pauses.last != lastIndex {
                    pauses.append(lastIndex)
                }
                continue
            }
            words.append(word)
            let bare = trimmingClosers(token)
            if let last = bare.last, ",;:—–".contains(last) { pauses.append(words.count - 1) }
        }
        return (words, pauses)
    }
}
