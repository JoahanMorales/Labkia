import SwiftUI
import UIKit

/// Dirección elegida: **Brisa** (ronda 1), variante **Aire** (ronda 2): cielo en degradado y cristal (Liquid Glass).
/// La ronda 3 prueba tres variaciones de Aire; Joahan y Cristopher eligen una viendo docs/design-lock/ y luego se
/// borran las otras dos y `Theme.current` queda fijo.
enum AireVariant: String, CaseIterable, Identifiable, Sendable {
    /// Cielo de amanecer: del azul pastel a un durazno muy suave. El progreso es un sol que sale.
    case amanecer
    /// Teleprompter con profundidad: la oración actual nítida, la anterior y la siguiente desenfocadas.
    case foco
    /// Nubes de cristal: la pista llega en una nube que señala dónde retomar.
    case nube
    var id: String { rawValue }
}

/// Tokens de Brisa. Ninguna vista escribe un color a mano: todo sale de aquí (docs/ios/GUIDE.md §3).
/// El azul pastel va en superficies; el texto usa azul profundo con contraste AA (≥ 4.5:1) en claro y oscuro.
struct Theme: Sendable {
    let variant: AireVariant

    let background = Color.dynamic(light: 0xEAF3FB, dark: 0x0E1A2B)
    let sky = Color.dynamic(light: 0xCFE4F7, dark: 0x16304F)         // parte alta del cielo
    let dawn = Color.dynamic(light: 0xFBE9DD, dark: 0x2A2540)        // parte baja del cielo de Amanecer
    let sun = Color.dynamic(light: 0xFFD3AE, dark: 0x6A4A62)         // resplandor del sol de Amanecer
    let surface = Color.dynamic(light: 0xFFFFFF, dark: 0x16263C)
    let accent = Color.dynamic(light: 0xB9D8F2, dark: 0x3C6E9E)      // azul pastel: superficies y realces
    let ink = Color.dynamic(light: 0x0F2D52, dark: 0xE7F0FA)         // texto principal
    let inkSoft = Color.dynamic(light: 0x3D5A7A, dark: 0xA9BDD3)     // texto secundario
    let inkFaint = Color.dynamic(light: 0x6C86A3, dark: 0x7189A6)    // lo que sigue del guion (≥ 3:1, texto grande)
    let cue = Color.dynamic(light: 0x1F5FA8, dark: 0x8CC2F5)         // la pista activa
    let cueGlow = Color.dynamic(light: 0xD3E7FA, dark: 0x1F4670)     // fondo de las palabras sopladas
    let wind = Color.dynamic(light: 0x8DBDE8, dark: 0x4F86BC)        // trazos de viento
    let line = Color.dynamic(light: 0xD5E3F0, dark: 0x253A55)        // divisores

    /// Mapa de calor. No depende solo del color (daltonismo): "casi" va subrayado con puntos y "se traba" va
    /// resaltado y en negrita. Dominada no lleva marca.
    let heatAlmost = Color.dynamic(light: 0xB7791F, dark: 0xE8B85A)
    let heatStuck = Color.dynamic(light: 0xF8D3CA, dark: 0x5A2C35)
    let heatStuckInk = Color.dynamic(light: 0x8A2A1C, dark: 0xFFD9D2)

    static func make(_ variant: AireVariant) -> Theme { Theme(variant: variant) }

    /// La variante en uso. Hasta la elección se puede cambiar con el argumento de arranque `-designVariant`.
    static var current: Theme {
        let name = UserDefaults.standard.string(forKey: "designVariant") ?? AireVariant.amanecer.rawValue
        return make(AireVariant(rawValue: name) ?? .amanecer)
    }

    var cornerRadius: CGFloat { 24 }

    /// La parte baja del cielo.
    var horizon: Color { variant == .amanecer ? dawn : background }

    func title(_ style: Font.TextStyle = .largeTitle) -> Font { .system(style, design: .rounded, weight: .semibold) }
    func body(_ style: Font.TextStyle = .body) -> Font { .system(style, design: .rounded) }
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = Theme.make(.amanecer)
}

extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

extension Color {
    /// Un color que cambia con el modo claro u oscuro.
    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}
