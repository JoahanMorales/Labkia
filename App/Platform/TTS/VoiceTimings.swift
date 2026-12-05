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
    static func align(_ heard: [Heard], to words: [String], duration: Double) -> [Double]? { nil }
}
