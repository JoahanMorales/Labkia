import Charts
import SwiftUI

// Pantallas de muestra de la ronda 3 del design lock (LBK-017): tres variaciones de Aire con datos de muestra del
// pitch. Tras la elección quedan como pantallas de referencia que LBK-019 y LBK-032 copian (DESIGN.md).

private enum Sample {
    static let previous = "La app escucha tu voz, sigue tu texto palabra por palabra y sabe exactamente en qué parte vas."
    static let said = "Cuando te quedas callado a media idea Labkia te sopla"
    static let cue = "al oído"
    static let rest = "las dos palabras que siguen para que retomes sin mirar la pantalla."
    static let following = "Si sigues trabado te da más palabras y al final el resto de la oración."
    static let heat: [(String, Int)] = [
        ("Cuando", 0), ("te", 0), ("quedas", 0), ("callado", 1), ("a", 0), ("media", 1), ("idea", 1), ("Labkia", 0),
        ("te", 0), ("sopla", 0), ("al", 2), ("oído", 2), ("las", 1), ("dos", 0), ("palabras", 0), ("que", 0),
        ("siguen…", 0), ("Puedes", 2), ("ensayar", 2), ("tu", 1), ("primer", 0), ("guion", 0), ("gratis.", 0),
    ]
    static let sessions: [(Int, Int)] = [(1, 9), (2, 7), (3, 7), (4, 5), (5, 4), (6, 2)]
    static let points: [(String, String, Int)] = [
        ("al oído", "Oración 7 · 4 trabas · necesitaste la media", 4),
        ("Puedes ensayar", "Cambio a precios · 3 trabas", 3),
        ("callado a media idea", "Oración 7 · ya mejora sin ayuda", 1),
    ]
}

// MARK: - Ensayo

struct RehearsalMock: View {
    @Environment(\.theme) private var theme

    var body: some View {
        ZStack {
            SkyBackground()
            switch theme.variant {
            case .amanecer: amanecer
            case .foco: foco
            case .nube: nube
            }
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Ensayando").font(theme.body(.caption).weight(.semibold)).foregroundStyle(theme.cue)
                Text("Pitch de Labkia").font(theme.title(.headline)).foregroundStyle(theme.ink)
            }
            Spacer()
            Text("7 de 20").font(theme.body(.subheadline).monospacedDigit()).foregroundStyle(theme.inkSoft)
        }
    }

    private var progress: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(theme.accent.opacity(0.35))
                Capsule().fill(LinearGradient(colors: [theme.wind, theme.cue], startPoint: .leading, endPoint: .trailing))
                    .frame(width: proxy.size.width * 7 / 20)
            }
        }
        .frame(height: 6)
        .accessibilityElement()
        .accessibilityLabel("Oración 7 de 20")
    }

    /// Lo dicho en tinta, lo soplado resaltado y lo que sigue atenuado.
    private func sentence(_ style: Font.TextStyle) -> some View {
        var said = AttributedString(Sample.said + " ")
        said.foregroundColor = theme.ink
        var cue = AttributedString(Sample.cue)
        cue.foregroundColor = theme.cue
        cue.backgroundColor = theme.cueGlow
        cue.font = theme.title(style).weight(.bold)
        var rest = AttributedString(" " + Sample.rest)
        rest.foregroundColor = theme.inkFaint
        return Text(said + cue + rest).font(theme.title(style).weight(.medium)).lineSpacing(7)
    }

    private var cueLine: some View {
        HStack(spacing: 10) {
            Image(systemName: "wind").foregroundStyle(theme.cue)
            Text("Te soplé «\(Sample.cue)»").foregroundStyle(theme.inkSoft)
            CueLadder(level: 1)
        }
        .font(theme.body(.subheadline))
    }

    private var controlBar: some View {
        HStack(spacing: 10) {
            Button {} label: {
                Image(systemName: "pause.fill").font(.title3).foregroundStyle(theme.ink).frame(width: 52, height: 52)
            }
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel("Pausa")
            WindView(intensity: 0.2, lines: 3).frame(height: 36)
            Button {} label: {
                Image(systemName: "stop.fill").font(.title3).foregroundStyle(theme.ink).frame(width: 52, height: 52)
            }
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel("Terminar")
        }
        .padding(6)
        .glassEffect(.regular, in: .capsule)
    }

    private var amanecer: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            progress.padding(.top, 14)
            Spacer(minLength: 24).frame(maxHeight: 130)
            sentence(.title)
            cueLine.padding(.top, 20)
            Spacer()
            controlBar
        }
        .padding(.horizontal, 24).padding(.vertical, 12)
    }

    /// Teleprompter con profundidad: la oración actual en una lente de cristal, las vecinas desenfocadas.
    private var foco: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            progress.padding(.top, 14)
            Spacer(minLength: 16)
            Text(Sample.previous).font(theme.title(.title3).weight(.medium)).foregroundStyle(theme.inkFaint)
                .lineLimit(2).blur(radius: 1.6).opacity(0.7).padding(.horizontal, 8)
            VStack(alignment: .leading, spacing: 16) {
                sentence(.title2).fixedSize(horizontal: false, vertical: true)
                CueBubble(words: Sample.cue, level: 1)
            }
            .padding(20)
            .glassEffect(.regular, in: .rect(cornerRadius: theme.cornerRadius))
            .padding(.vertical, 18)
            Text(Sample.following).font(theme.title(.title3).weight(.medium)).foregroundStyle(theme.inkFaint)
                .lineLimit(2).blur(radius: 1.6).opacity(0.7).padding(.horizontal, 8)
            Spacer(minLength: 16)
            HStack(spacing: 28) {
                Spacer()
                roundButton("pause.fill", "Pausa", size: 54)
                ZStack {
                    WindRing().frame(width: 92, height: 92)
                    roundButton("stop.fill", "Terminar", size: 70)
                }
                roundButton("text.alignleft", "Ver guion", size: 54)
                Spacer()
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 12)
    }

    private func roundButton(_ symbol: String, _ label: String, size: CGFloat) -> some View {
        Button {} label: {
            Image(systemName: symbol).font(size > 60 ? .title2 : .title3).foregroundStyle(theme.ink)
                .frame(width: size, height: size)
        }
        .glassEffect(.regular.interactive(), in: .circle)
        .accessibilityLabel(label)
    }

    /// Nubes de cristal arriba; la pista llega en una nube.
    private var nube: some View {
        ZStack(alignment: .top) {
            DriftingClouds().frame(height: 170).padding(.top, 110)
            VStack(alignment: .leading, spacing: 0) {
                header
                progress.padding(.top, 14)
                Spacer(minLength: 24).frame(maxHeight: 150)
                sentence(.title)
                CloudCue(words: Sample.cue, level: 1).padding(.top, 14)
                Spacer()
                HStack {
                    QuietButton(title: "Pausa", systemImage: "pause.fill")
                    Spacer()
                    QuietButton(title: "Terminar", systemImage: "stop.fill")
                }
            }
            .padding(.horizontal, 24).padding(.vertical, 12)
        }
    }
}

// MARK: - Tu progreso

struct DashboardMock: View {
    @Environment(\.theme) private var theme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(theme.variant == .amanecer ? "Buenos días" : "Tu progreso").font(theme.title())
                        .foregroundStyle(theme.ink)
                    Text("Pitch de Labkia · tu presentación es en 5 días").font(theme.body(.subheadline))
                        .foregroundStyle(theme.inkSoft)
                }
                .padding(.bottom, 4)
                switch theme.variant {
                case .amanecer:
                    LabkiaCard { SunriseGauge(value: 0.72).frame(maxWidth: .infinity); trendRow }
                    heatCard
                    practiceCard
                case .foco:
                    focusCard
                    HStack(spacing: 12) {
                        tile("72 %", "listo")
                        tile("2", "trabas · antes 9")
                    }
                    heatCard
                    LabkiaCard {
                        Text("Trabas por ensayo").font(theme.title(.headline)).foregroundStyle(theme.ink)
                        trendChart.frame(height: 80)
                    }
                case .nube:
                    ZStack {
                        CloudShape().fill(.clear).glassEffect(.regular, in: CloudShape())
                        VStack(spacing: 0) {
                            Text("72 %").font(.system(size: 58, weight: .semibold, design: .rounded).monospacedDigit())
                                .foregroundStyle(theme.ink)
                            Text("listo para tu presentación").font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
                        }
                        .offset(y: 14)
                    }
                    .frame(height: 230)
                    LabkiaCard { trendRow }
                    heatCard
                    practiceCard
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
        }
        .scrollContentBackground(.hidden)
        .background { SkyBackground() }
    }

    private var heatCard: some View {
        LabkiaCard {
            Text("Dónde te trabas").font(theme.title(.headline)).foregroundStyle(theme.ink)
            HeatScript(words: Sample.heat, style: .body)
            HeatLegend()
        }
    }

    private var practiceCard: some View {
        LabkiaCard {
            Text("Practica esto primero").font(theme.title(.headline)).foregroundStyle(theme.ink)
            ForEach(Sample.points, id: \.0) { point in
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("«\(point.0)»").font(theme.body(.body).weight(.semibold)).foregroundStyle(theme.ink)
                        Text(point.1).font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
                    }
                    Spacer()
                    HStack(spacing: 3) {
                        ForEach(0..<4, id: \.self) { i in
                            Capsule().fill(i < point.2 ? theme.heatStuckInk.opacity(0.8) : theme.line)
                                .frame(width: 5, height: 14)
                        }
                    }
                    .accessibilityLabel("\(point.2) trabas")
                }
            }
            PrimaryButton(title: "Calentamiento de 3 min", systemImage: "wind").padding(.top, 4)
        }
    }

    /// Foco: lo primero es qué practicar hoy.
    private var focusCard: some View {
        LabkiaCard {
            Text("Antes de tu presentación").font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.cue)
            Text("Practica «al oído»").font(theme.title(.title)).foregroundStyle(theme.ink)
            Text("Oración 7 · te trabaste 4 veces y necesitaste la pista media. Después: «Puedes ensayar», al cambiar a precios.")
                .font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
            PrimaryButton(title: "Calentamiento de 3 min", systemImage: "wind").padding(.top, 6)
        }
    }

    private func tile(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(theme.title(.largeTitle).monospacedDigit()).foregroundStyle(theme.ink)
            Text(label).font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: theme.cornerRadius))
    }

    private var trendRow: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("2").font(theme.title(.title).monospacedDigit()).foregroundStyle(theme.ink)
                    Label("antes 9", systemImage: "arrow.down.right").font(theme.body(.caption).weight(.semibold))
                        .foregroundStyle(theme.cue)
                }
                Text("trabas en el último ensayo").font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
            }
            trendChart.frame(height: 56)
        }
    }

    /// Trabas por ensayo: una corriente que baja.
    private var trendChart: some View {
        Chart(Sample.sessions, id: \.0) { session in
            AreaMark(x: .value("Ensayo", session.0), y: .value("Trabas", session.1))
                .interpolationMethod(.catmullRom)
                .foregroundStyle(LinearGradient(colors: [theme.accent.opacity(0.6), theme.accent.opacity(0)],
                                                startPoint: .top, endPoint: .bottom))
            LineMark(x: .value("Ensayo", session.0), y: .value("Trabas", session.1))
                .interpolationMethod(.catmullRom)
                .foregroundStyle(theme.cue)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
        }
        .chartXScale(domain: 1...6)
        .chartYScale(domain: 0...10)
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .accessibilityLabel("Trabas por ensayo: de 9 a 2 en seis ensayos")
    }
}

// MARK: - Piezas de las variaciones

/// Amanecer: la preparación es un sol que sale sobre el horizonte.
struct SunriseGauge: View {
    @Environment(\.theme) private var theme
    let value: Double

    var body: some View {
        VStack(spacing: 0) {
            Canvas { canvas, size in
                let center = CGPoint(x: size.width / 2, y: size.height - 4)
                let radius = min(size.width / 2 - 16, size.height - 20)
                var arc = Path()
                arc.addArc(center: center, radius: radius, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
                canvas.stroke(arc, with: .color(theme.accent.opacity(0.5)), style: StrokeStyle(lineWidth: 3, dash: [2, 7]))
                var walked = Path()
                walked.addArc(center: center, radius: radius, startAngle: .degrees(180),
                              endAngle: .degrees(180 + 180 * value), clockwise: false)
                canvas.stroke(walked, with: .linearGradient(Gradient(colors: [theme.wind, theme.cue]),
                                                            startPoint: CGPoint(x: center.x - radius, y: center.y),
                                                            endPoint: CGPoint(x: center.x + radius, y: center.y)),
                              style: StrokeStyle(lineWidth: 4, lineCap: .round))
                let angle = Angle.degrees(180 + 180 * value).radians
                let sun = CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
                canvas.fill(Path(ellipseIn: CGRect(x: sun.x - 26, y: sun.y - 26, width: 52, height: 52)),
                            with: .color(theme.sun.opacity(0.55)))
                canvas.fill(Path(ellipseIn: CGRect(x: sun.x - 13, y: sun.y - 13, width: 26, height: 26)),
                            with: .color(theme.sun))
                var horizon = Path()
                horizon.move(to: CGPoint(x: 0, y: center.y))
                horizon.addLine(to: CGPoint(x: size.width, y: center.y))
                canvas.stroke(horizon, with: .color(theme.line), lineWidth: 1.5)
            }
            .frame(height: 140)
            .overlay(alignment: .bottom) {
                VStack(spacing: 0) {
                    Text("72 %").font(.system(size: 46, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(theme.ink)
                    Text("listo").font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
                }
                .padding(.bottom, 12)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Preparación \(Int(value * 100)) por ciento")
    }
}

/// Foco: anillo de viento alrededor del botón de terminar; crece con tu voz.
struct WindRing: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let time = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            Canvas { canvas, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                for ring in 0..<3 {
                    var path = Path()
                    for step in 0...90 {
                        let a = Double(step) / 90 * .pi * 2
                        let wobble = sin(a * 5 + time * 2 + Double(ring)) * 2.5
                        let r = size.width / 2 - 4 - Double(ring) * 3 + wobble
                        let point = CGPoint(x: center.x + cos(a) * r, y: center.y + sin(a) * r)
                        step == 0 ? path.move(to: point) : path.addLine(to: point)
                    }
                    canvas.stroke(path, with: .color(theme.wind.opacity(0.7 - Double(ring) * 0.2)), lineWidth: 1.5)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Nube: silueta de nube (para cristal).
struct CloudShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var path = Path()
        path.addRoundedRect(in: CGRect(x: rect.minX, y: rect.minY + h * 0.42, width: w, height: h * 0.58),
                            cornerSize: CGSize(width: h * 0.29, height: h * 0.29))
        path.addEllipse(in: CGRect(x: rect.minX + w * 0.12, y: rect.minY + h * 0.18, width: w * 0.34, height: h * 0.62))
        path.addEllipse(in: CGRect(x: rect.minX + w * 0.34, y: rect.minY, width: w * 0.4, height: h * 0.75))
        path.addEllipse(in: CGRect(x: rect.minX + w * 0.6, y: rect.minY + h * 0.22, width: w * 0.28, height: h * 0.52))
        return path
    }
}

/// Nubes de cristal que pasan despacio (quietas con Reduce Motion).
struct DriftingClouds: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: reduceMotion)) { context in
            let time = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            GeometryReader { proxy in
                let w = proxy.size.width
                ForEach(0..<3, id: \.self) { i in
                    let size = [CGSize(width: 150, height: 80), CGSize(width: 100, height: 54), CGSize(width: 120, height: 64)][i]
                    let x = (Double(i) * w * 0.42 + time * (6 + Double(i) * 2)).truncatingRemainder(dividingBy: w + 160) - 80
                    CloudShape().fill(.clear).glassEffect(.regular, in: CloudShape())
                        .frame(width: size.width, height: size.height)
                        .position(x: x, y: [60, 115, 40][i])
                        .opacity(0.9)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Nube: la pista llega en una nube de cristal.
struct CloudCue: View {
    @Environment(\.theme) private var theme
    let words: String
    var level = 1

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: "wind").font(.headline)
                Text(words).font(theme.title(.title3))
            }
            .foregroundStyle(theme.cue)
            HStack(spacing: 8) {
                Text(["", "Pista corta", "Pista media", "Pista larga"][level]).font(theme.body(.caption))
                    .foregroundStyle(theme.inkSoft)
                CueLadder(level: level)
            }
        }
        .padding(.top, 34).padding(.bottom, 16).padding(.horizontal, 30)
        .background {
            CloudShape().fill(.clear).glassEffect(.regular.tint(theme.accent.opacity(0.35)), in: CloudShape())
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Ícono

/// Cuatro versiones del ícono B (Tinta). Sin SF Symbols: la licencia no permite usarlos en íconos de app.
struct IconsMock: View {
    @Environment(\.theme) private var theme

    private let navy = Color(hex: 0x0F2D52)
    private let pastel = Color(hex: 0xB9D8F2)

    var body: some View {
        VStack(spacing: 34) {
            Text("Ícono B · cuatro versiones").font(theme.title(.title2)).foregroundStyle(theme.ink)
            HStack(spacing: 22) {
                icon("B1 · Original") { navy } glyph: {
                    WindGlyph().stroke(pastel, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                }
                icon("B2 · Noche") {
                    LinearGradient(colors: [Color(hex: 0x24518A), navy, Color(hex: 0x081A33)], startPoint: .top,
                                   endPoint: .bottom)
                } glyph: {
                    WindGlyph().stroke(pastel, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                        .shadow(color: pastel.opacity(0.8), radius: 8)
                }
            }
            HStack(spacing: 22) {
                icon("B3 · Brisa") { navy } glyph: {
                    WindGlyph().stroke(LinearGradient(colors: [.white, pastel, Color(hex: 0x6FA8DC)],
                                                      startPoint: .leading, endPoint: .trailing),
                                       style: StrokeStyle(lineWidth: 9, lineCap: .round))
                }
                icon("B4 · Palabra") { navy } glyph: {
                    ZStack {
                        WindGlyph().stroke(pastel, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                        Circle().fill(Color(hex: 0xFFD3AE)).frame(width: 18, height: 18).offset(x: -40, y: -18)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.background.ignoresSafeArea())
    }

    private func icon<Fill: View, Glyph: View>(_ name: String, @ViewBuilder fill: () -> Fill,
                                                @ViewBuilder glyph: () -> Glyph) -> some View {
        VStack(spacing: 10) {
            ZStack {
                fill()
                glyph().frame(width: 104, height: 84)
            }
            .frame(width: 150, height: 150)
            .clipShape(.rect(cornerRadius: 34, style: .continuous))
            .shadow(color: .black.opacity(0.12), radius: 10, y: 6)
            Text(name).font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.inkSoft)
        }
    }
}

/// El glifo del viento de Labkia: tres corrientes, la de arriba y la de abajo terminan en rizo.
struct WindGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var path = Path()
        path.move(to: CGPoint(x: 0, y: h * 0.28))
        path.addLine(to: CGPoint(x: w * 0.7, y: h * 0.28))
        path.addArc(center: CGPoint(x: w * 0.7, y: h * 0.14), radius: h * 0.14, startAngle: .degrees(90),
                    endAngle: .degrees(-165), clockwise: true)
        path.move(to: CGPoint(x: w * 0.12, y: h * 0.55))
        path.addLine(to: CGPoint(x: w * 0.96, y: h * 0.55))
        path.move(to: CGPoint(x: w * 0.04, y: h * 0.82))
        path.addLine(to: CGPoint(x: w * 0.55, y: h * 0.82))
        path.addArc(center: CGPoint(x: w * 0.55, y: h * 0.96), radius: h * 0.14, startAngle: .degrees(-90),
                    endAngle: .degrees(165), clockwise: false)
        return path
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}
