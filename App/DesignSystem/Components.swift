import SwiftUI

/// Tarjeta base: cristal (Liquid Glass) sobre el cielo.
struct LabkiaCard<Content: View>: View {
    @Environment(\.theme) private var theme
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .glassEffect(.regular, in: .rect(cornerRadius: theme.cornerRadius))
    }
}

/// La escalera de la pista: corta, media, larga. Muestra en qué escalón vas.
struct CueLadder: View {
    @Environment(\.theme) private var theme
    let level: Int   // 1 corta, 2 media, 3 larga

    var body: some View {
        HStack(spacing: 4) {
            ForEach(1...3, id: \.self) { step in
                Capsule().fill(step <= level ? theme.cue : theme.cue.opacity(0.2))
                    .frame(width: step <= level ? 16 : 8, height: 5)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(["", "Pista corta", "Pista media", "Pista larga"][level])
    }
}

/// La pista activa: lo que Labkia te sopla.
struct CueBubble: View {
    @Environment(\.theme) private var theme
    let words: String
    var level = 1

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "wind").font(.title3.weight(.semibold)).foregroundStyle(theme.cue)
            VStack(alignment: .leading, spacing: 4) {
                Text(words).font(theme.title(.title3)).foregroundStyle(theme.cue)
                HStack(spacing: 8) {
                    Text(["", "Pista corta", "Pista media", "Pista larga"][level]).font(theme.body(.caption))
                        .foregroundStyle(theme.inkSoft)
                    CueLadder(level: level)
                }
            }
        }
        .padding(.leading, 16).padding(.trailing, 22).padding(.vertical, 12)
        .glassEffect(.regular.tint(theme.accent.opacity(0.4)), in: .capsule)
        .accessibilityElement(children: .combine)
    }
}

/// Botón principal.
struct PrimaryButton: View {
    @Environment(\.theme) private var theme
    let title: String
    var systemImage: String? = nil
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            Label { Text(title) } icon: { if let systemImage { Image(systemName: systemImage) } }
                .font(theme.body(.headline)).frame(maxWidth: .infinity).padding(.vertical, 15)
        }
        .foregroundStyle(theme.background)
        .background(theme.ink, in: .capsule)
    }
}

/// Botón secundario: no compite con el guion durante el ensayo.
struct QuietButton: View {
    @Environment(\.theme) private var theme
    let title: String
    let systemImage: String
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage).font(theme.body(.subheadline).weight(.semibold))
                .padding(.horizontal, 16).padding(.vertical, 10)
        }
        .foregroundStyle(theme.ink)
        .glassEffect(.regular.interactive(), in: .capsule)
    }
}

/// Anillo de preparación (Corriente y Aire).
struct ReadinessRing: View {
    @Environment(\.theme) private var theme
    let value: Double

    var body: some View {
        ZStack {
            Circle().stroke(theme.accent.opacity(0.35), lineWidth: 12)
            Circle().trim(from: 0, to: value)
                .stroke(AngularGradient(colors: [theme.wind, theme.cue], center: .center,
                                        startAngle: .degrees(0), endAngle: .degrees(360 * value)),
                        style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(Int(value * 100))").font(theme.title(.largeTitle).monospacedDigit()).foregroundStyle(theme.ink)
                Text("%").font(theme.body(.caption).weight(.semibold)).foregroundStyle(theme.inkSoft)
            }
        }
        .frame(width: 118, height: 118)
        .accessibilityElement()
        .accessibilityLabel("Preparación \(Int(value * 100)) por ciento")
    }
}

/// El guion como mapa de calor, leído como texto. Dominada: sin marca; casi: subrayado con puntos;
/// se traba: resaltado y en negrita. La marca es la forma, no solo el color (daltonismo).
struct HeatScript: View {
    @Environment(\.theme) private var theme
    let words: [(String, Int)]
    var style: Font.TextStyle = .title3

    var body: some View {
        Text(attributed).font(theme.body(style)).lineSpacing(8).foregroundStyle(theme.ink)
    }

    private var attributed: AttributedString {
        var result = AttributedString()
        for (index, word) in words.enumerated() {
            var piece = AttributedString(word.0)
            switch word.1 {
            case 1:
                piece.underlineStyle = Text.LineStyle(pattern: .dot, color: theme.heatAlmost)
            case 2:
                piece.backgroundColor = theme.heatStuck
                piece.foregroundColor = theme.heatStuckInk
                piece.font = theme.body(style).weight(.bold)
            default: break
            }
            result += piece
            if index < words.count - 1 { result += AttributedString(" ") }
        }
        return result
    }
}

/// Leyenda del mapa de calor: muestra la forma de cada marca.
struct HeatLegend: View {
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 16) {
            Text("Dominada").foregroundStyle(theme.inkSoft)
            Text("Casi").underline(pattern: .dot, color: theme.heatAlmost).foregroundStyle(theme.inkSoft)
            Text(" Se traba ").bold().foregroundStyle(theme.heatStuckInk).background(theme.heatStuck)
        }
        .font(theme.body(.caption))
    }
}
