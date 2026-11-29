import SwiftUI
import UIKit

/// Las tres direcciones del design lock (IDEA §0: azul pastel y viento). Joahan y Cristopher eligen una viendo las
/// capturas de docs/design-lock/screens/; luego se borran las otras dos y `Theme.current` queda fijo.
enum DesignDirection: String, CaseIterable, Identifiable, Sendable {
    case brisa, cielo, papel
    var id: String { rawValue }
}

/// Tokens de una dirección. Ninguna vista escribe un color a mano: todo sale de aquí (docs/ios/GUIDE.md §3).
/// El azul pastel va en superficies; el texto usa azul profundo con contraste AA (≥ 4.5:1) en claro y oscuro.
struct Theme: Sendable {
    let direction: DesignDirection
    let background: Color
    let surface: Color
    let accent: Color          // azul pastel: superficies y realces
    let ink: Color             // texto principal
    let inkSoft: Color         // texto secundario
    let cue: Color             // la pista activa
    let wind: Color            // trazos de viento
    let heat: [Color]          // escala del mapa de calor (dominada → se traba), legible para daltonismo
    let titleDesign: Font.Design
    let bodyDesign: Font.Design

    static func make(_ direction: DesignDirection) -> Theme {
        switch direction {
        case .brisa:
            Theme(direction: direction,
                  background: .dynamic(light: 0xEAF3FB, dark: 0x0E1A2B),
                  surface: .dynamic(light: 0xFFFFFF, dark: 0x16263C),
                  accent: .dynamic(light: 0xB9D8F2, dark: 0x3C6E9E),
                  ink: .dynamic(light: 0x0F2D52, dark: 0xE7F0FA),
                  inkSoft: .dynamic(light: 0x3D5A7A, dark: 0xA9BDD3),
                  cue: .dynamic(light: 0x1F5FA8, dark: 0x8CC2F5),
                  wind: .dynamic(light: 0x8DBDE8, dark: 0x4F86BC),
                  heat: [.dynamic(light: 0xDCEBF8, dark: 0x1D3350), .dynamic(light: 0xF3D9A4, dark: 0x6E5524),
                         .dynamic(light: 0xE59A8C, dark: 0x8A3F33)],
                  titleDesign: .rounded, bodyDesign: .rounded)
        case .cielo:
            Theme(direction: direction,
                  background: .dynamic(light: 0xFBFDFF, dark: 0x0B1220),
                  surface: .dynamic(light: 0xEEF6FD, dark: 0x152238),
                  accent: .dynamic(light: 0xA8CFF0, dark: 0x2F5F8F),
                  ink: .dynamic(light: 0x10243F, dark: 0xEEF4FB),
                  inkSoft: .dynamic(light: 0x4A6380, dark: 0xA3B6CC),
                  cue: .dynamic(light: 0x2257A0, dark: 0x9CCBF7),
                  wind: .dynamic(light: 0xC5DFF5, dark: 0x3A5F87),
                  heat: [.dynamic(light: 0xE3F0FB, dark: 0x1A2C46), .dynamic(light: 0xF6DFAE, dark: 0x6A5226),
                         .dynamic(light: 0xEBA394, dark: 0x873D31)],
                  titleDesign: .default, bodyDesign: .default)
        case .papel:
            Theme(direction: direction,
                  background: .dynamic(light: 0xFAF6EE, dark: 0x1A1814),
                  surface: .dynamic(light: 0xFFFDF8, dark: 0x24211B),
                  accent: .dynamic(light: 0xBFD9EE, dark: 0x3F6688),
                  ink: .dynamic(light: 0x1C2A3A, dark: 0xF1EBDF),
                  inkSoft: .dynamic(light: 0x5B6572, dark: 0xB8AF9F),
                  cue: .dynamic(light: 0x2A5C93, dark: 0x9FC6EC),
                  wind: .dynamic(light: 0x9CC3E3, dark: 0x557A9C),
                  heat: [.dynamic(light: 0xE6EEF4, dark: 0x2B3036), .dynamic(light: 0xF0D59C, dark: 0x6B5628),
                         .dynamic(light: 0xDF9483, dark: 0x874235)],
                  titleDesign: .serif, bodyDesign: .default)
        }
    }

    /// La dirección en uso. Hasta la elección se puede cambiar con el argumento de arranque `-designDirection`.
    static var current: Theme {
        let name = UserDefaults.standard.string(forKey: "designDirection") ?? DesignDirection.brisa.rawValue
        return make(DesignDirection(rawValue: name) ?? .brisa)
    }

    func title(_ style: Font.TextStyle = .largeTitle) -> Font { .system(style, design: titleDesign, weight: .semibold) }
    func body(_ style: Font.TextStyle = .body) -> Font { .system(style, design: bodyDesign) }
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = Theme.make(.brisa)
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
