import Charts
import SwiftUI

// Pantallas de muestra de la ronda 2 del design lock (LBK-017): tres variantes de Brisa con datos de muestra del
// pitch. Se borran tras la elección, cuando cada pantalla real (LBK-019, LBK-032) copie su receta de DESIGN.md.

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
        switch theme.variant {
        case .corriente: corriente
        case .aire: aire
        case .susurro: susurro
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

    /// Lo dicho en tinta, lo soplado resaltado y lo que sigue atenuado.
    private func sentence(_ style: Font.TextStyle, inlineCue: Bool) -> some View {
        var said = AttributedString(Sample.said + " ")
        said.foregroundColor = theme.ink
        var cue = AttributedString(Sample.cue)
        cue.foregroundColor = inlineCue ? theme.cue : theme.inkFaint
        if inlineCue {
            cue.backgroundColor = theme.cueGlow
            cue.font = theme.title(style).weight(.bold)
        }
        var rest = AttributedString(" " + Sample.rest)
        rest.foregroundColor = theme.inkFaint
        return Text(said + cue + rest).font(theme.title(style).weight(.medium)).lineSpacing(7)
    }

    private var corriente: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            WindProgress(value: 6, total: 20).padding(.top, 14)
            Spacer(minLength: 24).frame(maxHeight: 110)
            Text(Sample.previous).font(theme.body(.subheadline)).foregroundStyle(theme.inkFaint).lineLimit(2)
                .padding(.bottom, 18)
            sentence(.title, inlineCue: false)
            CueBubble(words: Sample.cue, level: 1).padding(.top, 22)
            Spacer()
            WindView(intensity: 0.15, lines: 4).frame(height: 56)
            HStack {
                QuietButton(title: "Pausa", systemImage: "pause.fill")
                Spacer()
                QuietButton(title: "Terminar", systemImage: "stop.fill")
            }
            .padding(.top, 8)
        }
        .padding(.horizontal, 24).padding(.vertical, 12)
        .background(theme.background.ignoresSafeArea())
    }

    private var aire: some View {
        ZStack {
            SkyBackground()
            VStack(alignment: .leading, spacing: 0) {
                header
                ProgressView(value: 7, total: 20).tint(theme.cue).padding(.top, 14)
                Spacer(minLength: 24).frame(maxHeight: 150)
                sentence(.title, inlineCue: true)
                HStack(spacing: 10) {
                    Image(systemName: "wind").foregroundStyle(theme.cue)
                    Text("Te soplé «\(Sample.cue)»").foregroundStyle(theme.inkSoft)
                    CueLadder(level: 1)
                }
                .font(theme.body(.subheadline))
                .padding(.top, 20)
                Spacer()
                HStack(spacing: 14) {
                    WindView(intensity: 0.15, lines: 3).frame(height: 36)
                    Button {} label: {
                        Image(systemName: "stop.fill").font(.title3).foregroundStyle(theme.ink).frame(width: 56, height: 56)
                    }
                    .glassEffect(.regular.interactive(), in: .circle)
                    .accessibilityLabel("Terminar")
                }
                .padding(.leading, 18).padding(.trailing, 6).padding(.vertical, 6)
                .glassEffect(.regular, in: .capsule)
            }
            .padding(.horizontal, 24).padding(.vertical, 12)
        }
    }

    private var susurro: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Pitch de Labkia · 7 de 20").font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
                Spacer()
                Circle().fill(theme.cue).frame(width: 7, height: 7)
                Text("Escuchando").font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
            }
            Spacer()
            Text(Sample.previous).font(theme.body(.title3)).foregroundStyle(theme.inkFaint.opacity(0.7))
                .padding(.bottom, 26)
            HStack(alignment: .top, spacing: 0) {
                Rectangle().fill(theme.cue).frame(width: 3).padding(.trailing, 14)
                sentence(.title2, inlineCue: false)
            }
            .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .center, spacing: 10) {
                WhisperStroke().stroke(theme.wind, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .frame(width: 46, height: 20)
                Text(Sample.cue).font(theme.title(.title2).italic()).foregroundStyle(theme.cue)
            }
            .padding(.leading, 17).padding(.top, 16)
            Text(Sample.following).font(theme.body(.title3)).foregroundStyle(theme.inkFaint.opacity(0.7))
                .padding(.top, 26)
            Spacer()
            HStack {
                Spacer()
                Button("Terminar ensayo") {}.font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.cue)
                Spacer()
            }
        }
        .padding(.horizontal, 28).padding(.vertical, 12)
        .background(theme.background.ignoresSafeArea())
    }
}

// MARK: - Tu progreso

struct DashboardMock: View {
    @Environment(\.theme) private var theme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: theme.variant == .susurro ? 24 : 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Tu progreso").font(theme.title()).foregroundStyle(theme.ink)
                    Text("Pitch de Labkia · tu presentación es en 5 días").font(theme.body(.subheadline))
                        .foregroundStyle(theme.inkSoft)
                }
                .padding(.bottom, 4)
                hero
                LabkiaCard {
                    Text("Dónde te trabas").font(theme.title(.headline)).foregroundStyle(theme.ink)
                    HeatScript(words: Sample.heat, style: theme.variant == .susurro ? .title3 : .body)
                    HeatLegend()
                }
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
            .padding(.horizontal, 20).padding(.vertical, 12)
        }
        .scrollContentBackground(.hidden)
        .background {
            if theme.variant == .aire { SkyBackground() } else { theme.background.ignoresSafeArea() }
        }
    }

    @ViewBuilder private var hero: some View {
        switch theme.variant {
        case .corriente, .aire:
            LabkiaCard {
                HStack(spacing: 18) {
                    ReadinessRing(value: 0.72)
                    VStack(alignment: .leading, spacing: 10) {
                        stat("2", "trabas en el último ensayo", trend: "antes 9")
                        stat("6", "ensayos completos", trend: nil)
                    }
                }
                trendChart.frame(height: 70).padding(.top, 4)
            }
        case .susurro:
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("72 %").font(.system(size: 64, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(theme.ink)
                    Text("listo").font(theme.title(.title2)).foregroundStyle(theme.inkSoft)
                }
                Text("Ya no te trabas en casi nada. Lo que falta es el cambio a precios: ahí cae la mitad de tus trabas.")
                    .font(theme.body(.body)).foregroundStyle(theme.inkSoft)
                trendChart.frame(height: 60).padding(.top, 6)
                Rectangle().fill(theme.line).frame(height: 1).padding(.top, 12)
            }
        }
    }

    private func stat(_ value: String, _ label: String, trend: String?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value).font(theme.title(.title).monospacedDigit()).foregroundStyle(theme.ink)
                if let trend {
                    Label(trend, systemImage: "arrow.down.right").font(theme.body(.caption).weight(.semibold))
                        .foregroundStyle(theme.cue)
                }
            }
            Text(label).font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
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

// MARK: - Ícono

/// Tres propuestas de ícono (sin SF Symbols: la licencia no permite usarlos en íconos de app).
struct IconsMock: View {
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 34) {
            Text("Propuestas de ícono").font(theme.title(.title2)).foregroundStyle(theme.ink)
            HStack(spacing: 22) {
                icon("A · Soplo") {
                    LinearGradient(colors: [Color(hex: 0xCFE6FA), Color(hex: 0x7DB2E6)], startPoint: .topLeading,
                                   endPoint: .bottomTrailing)
                } glyph: { WindGlyph().stroke(.white, style: StrokeStyle(lineWidth: 9, lineCap: .round)) }
                icon("B · Tinta") {
                    Color(hex: 0x0F2D52)
                } glyph: { WindGlyph().stroke(Color(hex: 0xB9D8F2), style: StrokeStyle(lineWidth: 9, lineCap: .round)) }
            }
            HStack(spacing: 22) {
                icon("C · Susurro") {
                    Color(hex: 0xF4F9FE)
                } glyph: {
                    ZStack {
                        WindGlyph().stroke(Color(hex: 0x5E9ED8), style: StrokeStyle(lineWidth: 9, lineCap: .round))
                        Circle().fill(Color(hex: 0x0F2D52)).frame(width: 18, height: 18).offset(x: -40, y: -26)
                    }
                }
                icon("D · Cielo") {
                    LinearGradient(colors: [Color(hex: 0x1F5FA8), Color(hex: 0x8DBDE8)], startPoint: .top,
                                   endPoint: .bottom)
                } glyph: { WindGlyph().stroke(.white.opacity(0.95), style: StrokeStyle(lineWidth: 9, lineCap: .round)) }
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
        // Arriba: línea con rizo hacia arriba.
        path.move(to: CGPoint(x: 0, y: h * 0.28))
        path.addLine(to: CGPoint(x: w * 0.7, y: h * 0.28))
        path.addArc(center: CGPoint(x: w * 0.7, y: h * 0.14), radius: h * 0.14, startAngle: .degrees(90),
                    endAngle: .degrees(-165), clockwise: true)
        // Centro: línea larga.
        path.move(to: CGPoint(x: w * 0.12, y: h * 0.55))
        path.addLine(to: CGPoint(x: w * 0.96, y: h * 0.55))
        // Abajo: línea con rizo hacia abajo.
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
