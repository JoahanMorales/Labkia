import Foundation

/// Cómo llega la pista (LBK-061): por voz, como un susurro bajo, o solo en pantalla, en grande y sin sonido.
enum CueOutputMode: String, CaseIterable, Sendable {
    case voice, screen
}

/// Las preferencias de la pista que se recuerdan entre ensayos (`@AppStorage`).
enum CueOutput {
    static let modeKey = "labkiaCueMode"
    static let volumeKey = "labkiaCueVolume"
    /// El aviso de «no hay voz en español Mejorada» se muestra una sola vez.
    static let voiceNoticeKey = "labkiaCueVoiceNoticeShown"
    /// Por debajo de tu voz: ~40 % del volumen del sistema.
    static let defaultVolume = 0.4
}
