import Foundation

/// Lo que hay que pregenerar al guardar un guion (IDEA §5.2): un audio por oración con sus palabras, para que
/// `CueSpeaking` guarde cuándo empieza cada una (`SegmentAudio`). No genera audio.
public enum CueBuilder {
    public static func build(segments: [Segment]) -> [CueAudioRequest] {
        segments.map { segment in
            CueAudioRequest(segmentStableID: segment.stableID, text: segment.text,
                            words: SpokenTokens.of(segment))
        }
    }
}

/// La escalera de pistas (IDEA §5.2 [Decidido 2026-11-29]): la pista sale desde el puntero y crece mientras
/// sigas trabado. Corta → media → larga, cada escalón repitiendo desde el puntero; después de la larga, nada.
public enum CueLadder {
    /// Artículos y preposiciones: al inicio de oración, si la segunda palabra es una de estas, la corta da 3.
    static let functionWords: Set<String> = [
        "el", "la", "los", "las", "lo", "un", "una", "unos", "unas", "al", "del", "a", "de", "en", "con", "por",
        "para", "sin", "sobre", "entre", "hacia", "hasta", "desde", "y", "e", "o", "u", "que", "mi", "tu", "su",
    ]

    /// La siguiente pista después de `previous` (nil = la primera), en la posición `alignment`.
    /// Si el puntero está al final de una oración, la pista es el inicio de la siguiente.
    public static func next(after previous: CueLevel?, at alignment: AlignmentState, in segments: [Segment],
                            prior: PositionPrior = .neutral, config: DetectorConfig = .v0) -> Cue? {
        guard let (segment, start) = position(alignment, in: segments) else { return nil }
        let wanted: CueLevel
        switch previous {
        case nil: wanted = prior.startLevel
        case .corta?: wanted = .media
        case .media?: wanted = .larga
        case .larga?: return nil
        }

        let remaining = segment.words.count - start
        var level = wanted
        var count: Int
        switch wanted {
        case .corta:
            let atStart = start == 0
            let secondIsFunctionWord = remaining > 1 && functionWords.contains(segment.words[start + 1])
            count = atStart && secondIsFunctionWord ? config.shortCueWordsAtSentenceStart : config.shortCueWords
        case .media:
            count = config.mediumCueWords
        case .larga:
            count = remaining
        }
        // Un escalón nunca pasa a la siguiente oración: si no cabe, da lo que queda y ya es la larga.
        if count >= remaining {
            count = remaining
            level = .larga
        }

        let tokens = SpokenTokens.of(segment)
        return Cue(segmentStableID: segment.stableID, segmentIndex: segment.index, startWord: start,
                   wordCount: count, level: level, text: tokens[start..<(start + count)].joined(separator: " "),
                   anticipated: !prior.isNeutral)
    }

    /// La oración y la palabra donde empieza la pista, saltando a la siguiente oración si el puntero está al final.
    private static func position(_ alignment: AlignmentState, in segments: [Segment]) -> (Segment, Int)? {
        guard segments.indices.contains(alignment.segmentIndex) else { return nil }
        let segment = segments[alignment.segmentIndex]
        if alignment.wordIndex < segment.words.count { return (segment, max(0, alignment.wordIndex)) }
        let nextIndex = alignment.segmentIndex + 1
        guard segments.indices.contains(nextIndex), !segments[nextIndex].words.isEmpty else { return nil }
        return (segments[nextIndex], 0)
    }
}

/// Las palabras de una oración tal como se escriben (con acentos y signos), una por cada palabra normalizada.
enum SpokenTokens {
    static func of(_ segment: Segment) -> [String] {
        let tokens = segment.text.split(whereSeparator: \.isWhitespace).map(String.init)
            .filter { token in token.contains { $0.isLetter || $0.isNumber } }
        // Si el texto y las palabras normalizadas no cuadran, se usan las normalizadas (nunca se corta mal).
        return tokens.count == segment.words.count ? tokens : segment.words
    }
}
