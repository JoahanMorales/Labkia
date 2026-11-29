import SwiftUI
import UIKit

/// Tokens de Labkia, dirección **Escenario** (design lock LBK-017, ronda 4): paleta Brisa (azul pastel y azul
/// profundo) sobre papel, y el ensayo en escena oscura con foco. Ninguna vista escribe un color a mano: todo sale de
/// aquí (docs/ios/GUIDE.md §3). El azul pastel va en superficies; el texto usa azul profundo con contraste AA.
struct Theme: Sendable {
    // Fuera del ensayo: papel y tarjetas.
    let background = Color.dynamic(light: 0xF5F8FC, dark: 0x0B1524)   // papel
    let surface = Color.dynamic(light: 0xFFFFFF, dark: 0x15233A)      // tarjetas y boleto
    let accent = Color.dynamic(light: 0xB9D8F2, dark: 0x3C6E9E)       // azul pastel: superficies y realces
    let ink = Color.dynamic(light: 0x0F2D52, dark: 0xE7F0FA)          // texto principal (AA)
    let inkSoft = Color.dynamic(light: 0x3D5A7A, dark: 0xA9BDD3)      // texto secundario (AA)
    let inkFaint = Color.dynamic(light: 0x6C86A3, dark: 0x7189A6)     // lo que sigue del guion; solo texto grande
    let cue = Color.dynamic(light: 0x1F5FA8, dark: 0x8CC2F5)          // la pista y las acciones
    let cueGlow = Color.dynamic(light: 0xD3E7FA, dark: 0x1F4670)      // fondo de la pista
    let wind = Color.dynamic(light: 0x8DBDE8, dark: 0x4F86BC)         // viento y oraciones fluidas
    let line = Color.dynamic(light: 0xD5E3F0, dark: 0x253A55)         // divisores

    // En escena (el ensayo): siempre oscuro, no deslumbra y se lee a un metro. Contraste AA sobre `stage`.
    let stage = Color.fixed(0x09121F)
    let spot = Color.fixed(0x8CC2F5)          // foco y pista
    let stageInk = Color.fixed(0xF1F6FC)      // lo dicho
    let stageSoft = Color.fixed(0xA3B7CF)     // lo que sigue de la oración, sobre el foco (≥ 4.5:1 sobre el foco)
    let stageDim = Color.fixed(0x6F86A3)      // textos secundarios fuera del foco (≥ 4.5:1 sobre `stage`)

    /// Mapa de calor, todo en azules (sin rojo ni amarillo): más intenso = más te costó. No depende solo del color
    /// (daltonismo): la diferencia es de luminosidad, «te trabaste» va en negrita y numerado, y en el texto
    /// «dudaste» va subrayado con puntos.
    /// Las tres barras tienen ≥ 3:1 contra `surface` (gráfico con significado, WCAG 1.4.11).
    let heatFluent = Color.dynamic(light: 0x6497CE, dark: 0x3F6E9E)     // fluida
    let heatAlmost = Color.dynamic(light: 0x2F6AAE, dark: 0x6FA8E0)     // dudaste
    let heatStuck = Color.dynamic(light: 0xD3E7FA, dark: 0x1F4670)      // fondo del resaltado en texto
    let heatStuckInk = Color.dynamic(light: 0x0F2D52, dark: 0xBFE2FF)   // te trabaste: lo más intenso
    let shadow = Color.fixed(0x0F2D52).opacity(0.10)                    // sombra del boleto

    static let current = Theme()

    let cornerRadius: CGFloat = 22

    func title(_ style: Font.TextStyle = .largeTitle) -> Font { .system(style, design: .rounded, weight: .semibold) }
    func body(_ style: Font.TextStyle = .body) -> Font { .system(style, design: .rounded) }
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = Theme()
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

    /// Un color igual en claro y oscuro (la escena).
    static func fixed(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}
