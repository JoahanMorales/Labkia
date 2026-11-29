import SwiftUI

/// El viento de Labkia: corrientes suaves que crecen con la voz (`intensity` de 0 a 1) y se calman en el silencio.
/// Con Reduce Motion activado se queda quieto (docs/ios/GUIDE.md §3). Durante el ensayo es un fondo, nunca compite
/// con la oración actual.
struct WindView: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var intensity: Double = 0.4
    var lines = 7
    var style: Style = .currents

    enum Style { case currents, clouds, strokes }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let time = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            Canvas { canvas, size in
                switch style {
                case .currents: drawCurrents(canvas, size: size, time: time)
                case .clouds: drawClouds(canvas, size: size, time: time)
                case .strokes: drawStrokes(canvas, size: size, time: time)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func drawCurrents(_ canvas: GraphicsContext, size: CGSize, time: Double) {
        for i in 0..<lines {
            let progress = Double(i) / Double(max(1, lines - 1))
            let y = size.height * (0.15 + 0.7 * progress)
            let amplitude = 6 + 18 * intensity * (1 - abs(progress - 0.5))
            var path = Path()
            path.move(to: CGPoint(x: 0, y: y))
            for x in stride(from: 0.0, through: size.width, by: 6) {
                let phase = x / size.width * .pi * 2 + time * (0.6 + 0.8 * intensity) + Double(i)
                path.addLine(to: CGPoint(x: x, y: y + sin(phase) * amplitude))
            }
            canvas.stroke(path, with: .color(theme.wind.opacity(0.35 + 0.4 * (1 - progress))),
                          style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
    }

    private func drawClouds(_ canvas: GraphicsContext, size: CGSize, time: Double) {
        for i in 0..<4 {
            let speed = 8 + 10 * intensity
            let x = (Double(i) * size.width / 3 + time * speed).truncatingRemainder(dividingBy: size.width + 160) - 80
            let y = size.height * (0.2 + 0.18 * Double(i % 3))
            for (dx, dy, r) in [(0.0, 0.0, 34.0), (30, -12, 26), (58, 0, 30), (28, 10, 28)] {
                canvas.fill(Path(ellipseIn: CGRect(x: x + dx - r, y: y + dy - r, width: r * 2, height: r * 1.4)),
                            with: .color(theme.wind.opacity(0.55)))
            }
        }
    }

    private func drawStrokes(_ canvas: GraphicsContext, size: CGSize, time: Double) {
        for i in 0..<5 {
            let y = size.height * (0.2 + 0.15 * Double(i))
            let offset = sin(time * 0.5 + Double(i)) * 12 * intensity
            var path = Path()
            path.move(to: CGPoint(x: size.width * 0.08 + offset, y: y))
            path.addCurve(to: CGPoint(x: size.width * 0.85 + offset, y: y - 6),
                          control1: CGPoint(x: size.width * 0.35, y: y - 22 - 10 * intensity),
                          control2: CGPoint(x: size.width * 0.6, y: y + 18))
            path.addQuadCurve(to: CGPoint(x: size.width * 0.78 + offset, y: y + 10),
                              control: CGPoint(x: size.width * 0.95 + offset, y: y + 4))
            canvas.stroke(path, with: .color(theme.wind.opacity(0.7)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
        }
    }
}
