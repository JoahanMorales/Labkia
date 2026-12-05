import Foundation
import LabkiaCore

/// En qué segundo de una grabación empieza cada palabra de la oración (LBK-066), a partir de lo que oyó el
/// reconocedor del teléfono.
enum VoiceTimings {
    /// Una palabra reconocida y el segundo en que empieza dentro de la grabación.
    struct Heard: Equatable, Sendable {
        var text: String
        var start: Double
    }

    /// Un inicio por palabra de la oración, o nil si se entendió menos de la mitad (la toma se repite).
    static func align(_ heard: [Heard], to words: [String], duration: Double) -> [Double]? {
        guard !words.isEmpty else { return nil }
        // Empareja en orden: cada palabra reconocida con la siguiente palabra igual de la oración (mirando pocas
        // palabras adelante, para que una repetida no salte media oración).
        var starts = [Double?](repeating: nil, count: words.count)
        var next = 0
        var matched = 0
        for item in heard {
            let text = TextNormalization.normalize(item.text)
            guard !text.isEmpty, next < words.count else { continue }
            let limit = min(words.count, next + lookahead)
            guard let index = (next..<limit).first(where: { words[$0] == text }) else { continue }
            starts[index] = item.start
            next = index + 1
            matched += 1
        }
        guard Double(matched) >= Double(words.count) * minimumMatched else { return nil }

        // Las que no se reconocieron se reparten entre sus vecinas; antes de la primera, desde su inicio hacia atrás.
        var times = [Double](repeating: 0, count: words.count)
        var index = 0
        while index < words.count {
            if let start = starts[index] { times[index] = start; index += 1; continue }
            let previous = index > 0 ? times[index - 1] : nil
            let following = (index..<words.count).first { starts[$0] != nil }
            let end = following.flatMap { starts[$0] } ?? duration
            let run = (following ?? words.count) - index
            let begin = previous ?? max(0, end - Double(run) * fallbackWordSeconds)
            let step = (end - begin) / Double(run + (previous == nil ? 0 : 1))
            for offset in 0..<run {
                times[index + offset] = begin + step * Double(offset + (previous == nil ? 0 : 1))
            }
            index += run
        }
        return times
    }

    /// Cuántas palabras adelante se busca la palabra reconocida.
    static let lookahead = 4
    /// Fracción de la oración que debe reconocerse para dar por buena la toma.
    static let minimumMatched = 0.5
    /// Lo que se supone que dura una palabra no reconocida al inicio de la toma.
    static let fallbackWordSeconds = 0.3
}
