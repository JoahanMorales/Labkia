import AVFoundation
import Foundation

/// Qué voz dice las pistas (LBK-055): la Voz personal del usuario si la creó en Ajustes → Accesibilidad → Voz personal
/// y dio permiso; si no, la mejor voz en español instalada (Premium > Mejorada > básica, es-MX primero). Todo pasa en
/// el teléfono: la Voz personal la genera y guarda iOS, Labkia solo la usa para sintetizar las pistas.
enum CueVoice {
    /// Lo que importa de una voz para elegir; separado de `AVSpeechSynthesisVoice` para poder probar la regla.
    struct Candidate: Equatable {
        var identifier: String
        var language: String
        var isPersonal: Bool
        /// 1 básica, 2 Mejorada, 3 Premium (`AVSpeechSynthesisVoiceQuality.rawValue`).
        var quality: Int
    }

    /// La regla: Voz personal en español si está permitida; si no, español de México antes que otro español, y dentro
    /// de eso la de mejor calidad. Una Voz personal en otro idioma no sirve: leería mal el guion.
    static func choose(_ candidates: [Candidate], personalAllowed: Bool) -> String? {
        let spanish = candidates.filter { $0.language.lowercased().hasPrefix("es") }
        if personalAllowed, let personal = spanish.first(where: \.isPersonal) { return personal.identifier }
        return spanish.filter { !$0.isPersonal }
            .max { a, b in
                let mxA = a.language.lowercased() == "es-mx", mxB = b.language.lowercased() == "es-mx"
                return mxA != mxB ? !mxA : a.quality < b.quality
            }?
            .identifier
    }

    /// Si conviene avisar que falta una voz en español Mejorada o Premium (la básica suena robótica). Una Voz
    /// personal en español permitida basta.
    static func needsBetterVoice(_ candidates: [Candidate], personalAllowed: Bool) -> Bool {
        let spanish = candidates.filter { $0.language.lowercased().hasPrefix("es") }
        if personalAllowed, spanish.contains(where: \.isPersonal) { return false }
        return !spanish.contains { !$0.isPersonal && $0.quality >= 2 }
    }

    /// Lo mismo con las voces instaladas y el permiso que ya existe.
    static func needsBetterVoice() -> Bool {
        return needsBetterVoice(installed(), personalAllowed: AVSpeechSynthesizer.personalVoiceAuthorizationStatus == .authorized)
    }

    /// Pide permiso para la Voz personal una sola vez (iOS muestra su propio aviso) y devuelve la voz elegida.
    static func current() async -> AVSpeechSynthesisVoice? {
        var status = AVSpeechSynthesizer.personalVoiceAuthorizationStatus
        if status == .notDetermined {
            status = await AVSpeechSynthesizer.requestPersonalVoiceAuthorization()
        }
        return resolve(personalAllowed: status == .authorized)
    }

    /// La voz elegida con el permiso que ya existe, sin preguntar (para el ensayo, que solo precarga).
    static func resolve(personalAllowed: Bool = AVSpeechSynthesizer.personalVoiceAuthorizationStatus == .authorized)
        -> AVSpeechSynthesisVoice? {
        if let id = choose(installed(), personalAllowed: personalAllowed),
           let voice = AVSpeechSynthesisVoice(identifier: id) {
            return voice
        }
        return AVSpeechSynthesisVoice(language: "es-MX")
    }

    /// Las voces instaladas en el teléfono, como candidatas.
    private static func installed() -> [Candidate] {
        AVSpeechSynthesisVoice.speechVoices().map {
            Candidate(identifier: $0.identifier, language: $0.language,
                      isPersonal: $0.voiceTraits.contains(.isPersonalVoice), quality: $0.quality.rawValue)
        }
    }

    /// Nombre de carpeta estable y seguro para una voz (el identificador trae puntos y a veces rutas).
    static func folderName(for identifier: String?) -> String {
        guard let identifier, !identifier.isEmpty else { return "voz-sistema" }
        let safe = identifier.map { $0.isLetter || $0.isNumber ? $0 : "-" }
        return "voz-" + String(safe.suffix(60))
    }
}
