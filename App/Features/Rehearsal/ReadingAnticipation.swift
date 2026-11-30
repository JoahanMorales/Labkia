import Foundation

/// Avance anticipado (LBK-056). El reconocedor de iOS confirma lo que dices con 1–2 s de retraso y a saltos de ~1 s
/// (medido en un iPhone 15 Pro); el resaltado se sentía atrasado. Mientras el micrófono te oye hablar, lo resaltado
/// avanza solo a tu ritmo (medido con lo que el reconocedor ya confirmó), hasta `maxLead` palabras por delante de lo
/// confirmado y nunca más allá del final de la oración. Nunca retrocede dentro de una oración; al cambiar de oración
/// se alinea con lo confirmado. Solo afecta lo que se ve: las pistas siguen saliendo del silencio y del alineador.
/// Con el ensayo real del 29-nov (iPhone 15 Pro), el retraso del resaltado bajó de p50 1.54 s / p90 2.98 s a
/// p50 0.68 s / p90 1.72 s; con 6 palabras y ritmo inicial 3.0 baja más, pero resalta palabras antes de decirlas.
struct ReadingAnticipation {
    static let maxLead = 4.0
    /// Ritmo inicial (≈ 140 palabras por minuto) hasta tener dos confirmaciones separadas.
    static let defaultRate = 2.3
    static let rateRange = 1.2...4.0
    /// Voz = RMS por encima de este múltiplo del ruido de fondo calibrado (el mismo criterio que el detector de pausas).
    static let speechFactor = 2.5
    static let minSpeechRMS = 0.003

    private(set) var segment = 0
    private(set) var confirmed = 0
    private var displayed = 0.0
    private var history: [(t: Double, voiced: Double, position: Int)] = []
    /// Segundos con voz desde el inicio: el ritmo se mide sobre el tiempo hablando, sin contar las pausas.
    private var voiced = 0.0
    private var calibration: [Double] = []
    private var noiseFloor: Double?

    /// La palabra hasta donde se resalta (índice de palabras de la oración, como `AlignmentState.wordIndex`).
    var displayedWord: Int { max(confirmed, Int(displayed)) }

    /// Lo que confirmó el alineador. `position`: posición en todo el guion, para medir el ritmo entre oraciones.
    mutating func confirm(segment: Int, word: Int, position: Int, at t: Double) {
        if segment != self.segment {
            self.segment = segment
            displayed = Double(word)
        } else {
            displayed = max(displayed, Double(word))
        }
        confirmed = word
        history.append((t, voiced, position))
        history.removeAll { t - $0.t > 8 }
    }

    /// Un cuadro de audio de `seconds`. Mientras se calibra solo aprende el ruido de fondo.
    mutating func frame(rms: Double, at t: Double, seconds: Double, calibrating: Bool, wordsInSegment: Int) {
        if calibrating {
            calibration.append(rms)
            return
        }
        if noiseFloor == nil {
            let sorted = calibration.sorted()
            noiseFloor = sorted.isEmpty ? 0 : sorted[sorted.count / 2]
        }
        guard rms > max((noiseFloor ?? 0) * Self.speechFactor, Self.minSpeechRMS) else { return }
        voiced += seconds
        let limit = min(Double(confirmed) + Self.maxLead, Double(wordsInSegment))
        displayed = min(max(displayed, Double(confirmed)) + rate * seconds, max(limit, Double(confirmed)))
    }

    /// Palabras por segundo hablando (sin pausas) de lo confirmado en los últimos 8 s; el ritmo inicial si aún no hay suficiente.
    var rate: Double {
        guard let first = history.first, let last = history.last, last.voiced - first.voiced >= 1.5,
              last.position > first.position else { return Self.defaultRate }
        let measured = Double(last.position - first.position) / (last.voiced - first.voiced)
        return min(max(measured, Self.rateRange.lowerBound), Self.rateRange.upperBound)
    }
}
