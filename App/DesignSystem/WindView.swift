import SwiftUI

/// El viento de Labkia: corrientes suaves que crecen con la voz (`intensity` de 0 a 1) y se calman en el silencio.
/// Con Reduce Motion se queda quieto (docs/ios/GUIDE.md §3). Siempre va en su propio espacio: nunca pasa por
/// debajo de texto.
struct WindView: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var intensity: Double = 0.4
    var lines = 5

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let time = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            Canvas { canvas, size in
                for i in 0..<lines {
                    let progress = Double(i) / Double(max(1, lines - 1))
                    let y = size.height * (0.2 + 0.6 * progress)
                    let amplitude = (3 + 14 * intensity) * (1.2 - abs(progress - 0.5))
                    var path = Path()
                    for x in stride(from: 0.0, through: size.width, by: 4) {
                        let phase = x / size.width * .pi * 2.4 + time * (0.7 + 1.2 * intensity) + Double(i) * 0.9
                        let point = CGPoint(x: x, y: y + sin(phase) * amplitude)
                        x == 0 ? path.move(to: point) : path.addLine(to: point)
                    }
                    let fade = 1 - abs(progress - 0.5) * 1.2
                    canvas.stroke(path, with: .linearGradient(
                        Gradient(colors: [theme.wind.opacity(0), theme.wind.opacity(0.9 * fade), theme.wind.opacity(0)]),
                        startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0)),
                        style: StrokeStyle(lineWidth: 1.6 + intensity, lineCap: .round))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// El cielo de Aire: degradado con nubes difusas que pasan despacio (quietas con Reduce Motion). En Amanecer la parte
/// baja se entibia y un sol difuso asoma por el horizonte.
struct SkyBackground: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: reduceMotion)) { context in
            let time = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            GeometryReader { proxy in
                let w = proxy.size.width, h = proxy.size.height
                ZStack {
                    LinearGradient(colors: [theme.sky, theme.background, theme.horizon], startPoint: .top, endPoint: .bottom)
                    if theme.variant == .amanecer {
                        Circle().fill(theme.sun.opacity(0.7)).frame(width: w * 1.1).blur(radius: 80)
                            .offset(y: h * 0.55)
                    }
                    ForEach(0..<3, id: \.self) { i in
                        let drift = sin(time / 9 + Double(i) * 2) * 40
                        Ellipse()
                            .fill(theme.accent.opacity(0.55))
                            .frame(width: w * 0.9, height: h * 0.22)
                            .blur(radius: 50)
                            .offset(x: drift + Double(i - 1) * w * 0.35, y: h * (-0.32 + 0.3 * Double(i)))
                    }
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
