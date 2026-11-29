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

/// Barra de avance de Corriente: una corriente con un punto por oración. Lo recorrido va en el azul de la pista.
struct WindProgress: View {
    @Environment(\.theme) private var theme
    let value: Int
    let total: Int

    var body: some View {
        Canvas { canvas, size in
            let mid = size.height / 2
            func y(_ x: Double) -> Double { mid + sin(x / size.width * .pi * 3) * size.height * 0.28 }
            var path = Path()
            for x in stride(from: 0.0, through: size.width, by: 2) {
                let point = CGPoint(x: x, y: y(x))
                x == 0 ? path.move(to: point) : path.addLine(to: point)
            }
            let done = size.width * Double(value) / Double(max(1, total - 1))
            canvas.stroke(path, with: .color(theme.wind.opacity(0.45)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            var walked = canvas
            walked.clip(to: Path(CGRect(x: 0, y: 0, width: done, height: size.height)))
            walked.stroke(path, with: .color(theme.cue), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            for i in 0..<total {
                let x = size.width * Double(i) / Double(max(1, total - 1))
                let current = i == value
                let r = current ? 6.0 : 2.5
                canvas.fill(Path(ellipseIn: CGRect(x: x - r, y: y(x) - r, width: r * 2, height: r * 2)),
                            with: .color(i <= value ? theme.cue : theme.wind.opacity(0.7)))
                if current {
                    canvas.stroke(Path(ellipseIn: CGRect(x: x - 10, y: y(x) - 10, width: 20, height: 20)),
                                  with: .color(theme.cue.opacity(0.3)), lineWidth: 2)
                }
            }
        }
        .frame(height: 30)
        .accessibilityElement()
        .accessibilityLabel("Oración \(value + 1) de \(total)")
    }
}

/// Fondo de Aire: degradado de cielo con nubes difusas que pasan despacio (quietas con Reduce Motion).
struct SkyBackground: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: reduceMotion)) { context in
            let time = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            GeometryReader { proxy in
                let w = proxy.size.width, h = proxy.size.height
                ZStack {
                    LinearGradient(colors: [theme.sky, theme.background], startPoint: .top, endPoint: .bottom)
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

/// El trazo de Susurro: un soplo dibujado a mano que entra por el margen.
struct WhisperStroke: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width, h = rect.height
        path.move(to: CGPoint(x: 0, y: h * 0.55))
        path.addCurve(to: CGPoint(x: w * 0.72, y: h * 0.45),
                      control1: CGPoint(x: w * 0.25, y: h * 0.1), control2: CGPoint(x: w * 0.45, y: h * 0.9))
        path.addCurve(to: CGPoint(x: w * 0.82, y: h * 0.1),
                      control1: CGPoint(x: w * 0.95, y: h * 0.1), control2: CGPoint(x: w * 0.9, y: h * -0.05))
        path.move(to: CGPoint(x: w * 0.1, y: h * 0.9))
        path.addCurve(to: CGPoint(x: w, y: h * 0.8),
                      control1: CGPoint(x: w * 0.4, y: h * 0.7), control2: CGPoint(x: w * 0.7, y: h * 1.05))
        return path
    }
}
