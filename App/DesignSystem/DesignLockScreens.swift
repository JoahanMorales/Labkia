import Charts
import SwiftUI

// Ronda 4 del design lock (LBK-017): tres conceptos de experiencia, cada uno con inicio, ensayo y tablero, sobre
// datos de muestra del pitch. Los colores propios de cada concepto viven en `Palette` mientras se elige; el elegido
// pasa a `Theme` y los otros dos se borran.

private enum Sample {
    static let said = "Cuando te quedas callado a media idea Labkia te sopla"
    static let cue = "al oído"
    static let rest = "las dos palabras que siguen para que retomes sin mirar la pantalla."
    /// Secciones del pitch: nombre corto, dominio (0–1) y su clima.
    static let sections: [(String, Double, String)] = [
        ("Problema", 0.95, "sun.max.fill"), ("Cómo", 0.70, "cloud.sun.fill"), ("Ventaja", 0.90, "sun.max.fill"),
        ("Precios", 0.40, "cloud.rain.fill"), ("Cierre", 0.85, "sun.max.fill"),
    ]
    static let sectionStarts = [0, 3, 9, 14, 17]
    static let sectionNames = ["Problema", "Cómo funciona", "Ventaja", "Precios", "Cierre"]
    /// Fluidez por oración (0–1): bajo = te trabas.
    static let fluency: [Double] = [1, 1, 0.9, 0.95, 0.9, 1, 0.45, 0.8, 0.9, 1, 0.9, 0.95, 0.85, 1, 0.3, 0.7, 0.85, 0.9, 1, 0.95]
    static let sessions: [(String, Int)] = [("Hoy", 2), ("Ayer", 4), ("Jue", 5), ("Mié", 7), ("Mar", 7), ("Lun", 9)]
    static let trend: [(Int, Int)] = [(1, 9), (2, 7), (3, 7), (4, 5), (5, 4), (6, 2)]
}

private enum Palette {
    // Clima: cielo de app del clima, en pastel.
    static let skyTop = Color.dynamic(light: 0x9CC8EF, dark: 0x0A1830)
    static let skyBottom = Color.dynamic(light: 0xE4F1FC, dark: 0x1E3E6A)
    // Escenario: el ensayo siempre en escena oscura (no deslumbra y se lee de lejos); lo demás en papel.
    static let stage = Color(hex: 0x09121F)
    static let spot = Color(hex: 0x8CC2F5)
    static let stageInk = Color(hex: 0xF1F6FC)
    static let stageDim = Color(hex: 0x6F86A3)
    static let paper = Color.dynamic(light: 0xF5F8FC, dark: 0x0B1524)
    static let card = Color.dynamic(light: 0xFFFFFF, dark: 0x15233A)
    // Respira: fondo en calma y la esfera de aire.
    static let calm = Color.dynamic(light: 0xF2F7FD, dark: 0x0A1322)
    static let orbCore = Color.dynamic(light: 0xFFFFFF, dark: 0xD8EBFB)
    static let orbMid = Color.dynamic(light: 0xB9D8F2, dark: 0x5B92C8)
    static let orbEdge = Color.dynamic(light: 0x8DBDE8, dark: 0x1F4670)
}

// MARK: - Entradas

struct HomeMock: View {
    @Environment(\.theme) private var theme
    var body: some View {
        switch theme.variant {
        case .clima: ClimaHome()
        case .escenario: EscenarioHome()
        case .respira: RespiraHome()
        }
    }
}

struct RehearsalMock: View {
    @Environment(\.theme) private var theme
    var body: some View {
        switch theme.variant {
        case .clima: ClimaRehearsal()
        case .escenario: EscenarioRehearsal()
        case .respira: RespiraRehearsal()
        }
    }
}

struct DashboardMock: View {
    @Environment(\.theme) private var theme
    var body: some View {
        switch theme.variant {
        case .clima: ClimaDashboard()
        case .escenario: EscenarioDashboard()
        case .respira: RespiraDashboard()
        }
    }
}

// MARK: - Piezas comunes

private func sentenceText(_ theme: Theme, _ style: Font.TextStyle, said: Color? = nil, rest: Color? = nil,
                          highlightCue: Bool = false) -> Text {
    var a = AttributedString(Sample.said + " ")
    a.foregroundColor = said ?? theme.ink
    var c = AttributedString(Sample.cue)
    c.foregroundColor = highlightCue ? theme.cue : (rest ?? theme.inkFaint)
    if highlightCue { c.font = theme.title(style).weight(.bold) }
    var r = AttributedString(" " + Sample.rest)
    r.foregroundColor = rest ?? theme.inkFaint
    return Text(a + c + r).font(theme.title(style).weight(.medium))
}

private struct SectionHeader: View {
    @Environment(\.theme) private var theme
    let title: String
    let symbol: String
    var color: Color? = nil
    var body: some View {
        Label(title.uppercased(), systemImage: symbol)
            .font(theme.body(.caption).weight(.semibold)).tracking(0.6)
            .foregroundStyle(color ?? theme.inkSoft)
    }
}

private struct RoundGlassButton: View {
    @Environment(\.theme) private var theme
    let symbol: String
    let label: String
    var size: CGFloat = 56
    var body: some View {
        Button {} label: {
            Image(systemName: symbol).font(size > 64 ? .title.weight(.semibold) : .title3).foregroundStyle(theme.ink)
                .frame(width: size, height: size)
        }
        .glassEffect(.regular.interactive(), in: .circle)
        .accessibilityLabel(label)
    }
}

// MARK: - Concepto 1 · Clima

private struct ClimaSky: View {
    var body: some View {
        LinearGradient(colors: [Palette.skyTop, Palette.skyBottom], startPoint: .top, endPoint: .bottom)
            .overlay { SkyBackground().opacity(0.6) }
            .ignoresSafeArea()
    }
}

/// Pronóstico por sección, como el pronóstico por hora de una app del clima.
private struct ForecastStrip: View {
    @Environment(\.theme) private var theme
    var large = false
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Sample.sections, id: \.0) { section in
                VStack(spacing: large ? 10 : 6) {
                    Text(section.0).font(theme.body(large ? .footnote : .caption2).weight(.medium))
                        .foregroundStyle(theme.inkSoft).lineLimit(1)
                    Image(systemName: section.2).symbolRenderingMode(.multicolor)
                        .font(large ? .title2 : .title3).frame(height: large ? 30 : 24)
                    Text("\(Int(section.1 * 100))%").font(theme.body(large ? .callout : .footnote).weight(.semibold))
                        .foregroundStyle(section.1 < 0.6 ? theme.heatStuckInk : theme.ink)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

private struct ClimaHome: View {
    @Environment(\.theme) private var theme
    var body: some View {
        ZStack {
            ClimaSky()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Text("Labkia").font(theme.title()).foregroundStyle(theme.ink)
                        Spacer()
                        RoundGlassButton(symbol: "plus", label: "Nuevo guion", size: 44)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeader(title: "Próxima presentación", symbol: "calendar", color: theme.cue)
                        Text("Pitch de Labkia").font(theme.title(.title2)).foregroundStyle(theme.ink)
                        Text("Viernes 4 de diciembre · en 5 días").font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
                        HStack(alignment: .center, spacing: 14) {
                            Text("72%").font(.system(size: 72, weight: .light, design: .rounded)).foregroundStyle(theme.ink)
                            VStack(alignment: .leading, spacing: 4) {
                                Image(systemName: "cloud.sun.fill").symbolRenderingMode(.multicolor).font(.title)
                                Text("Mayormente despejado").font(theme.body(.subheadline).weight(.semibold))
                                    .foregroundStyle(theme.ink)
                                Text("Lluvia en Precios").font(theme.body(.caption)).foregroundStyle(theme.inkSoft)
                            }
                        }
                        Divider().overlay(theme.line).padding(.vertical, 4)
                        ForecastStrip()
                        PrimaryButton(title: "Ensayar", systemImage: "mic.fill").padding(.top, 8)
                    }
                    .padding(20)
                    .glassEffect(.regular, in: .rect(cornerRadius: 28))
                    Text("Otros guiones").font(theme.title(.headline)).foregroundStyle(theme.ink).padding(.top, 4)
                    scriptRow("Defensa de tesis", "12 min · sin fecha", "cloud.fill")
                    scriptRow("Entrevista: preséntate", "1 min · lista", "sun.max.fill")
                }
                .padding(.horizontal, 20).padding(.vertical, 8)
            }
        }
    }

    private func scriptRow(_ title: String, _ detail: String, _ symbol: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).symbolRenderingMode(.multicolor).font(.title2).frame(width: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(theme.body(.body).weight(.semibold)).foregroundStyle(theme.ink)
                Text(detail).font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(theme.inkSoft)
        }
        .padding(16)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 20))
    }
}

/// Ráfaga: estelas de viento que cruzan detrás de la pista.
private struct GustStreaks: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let time = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            Canvas { canvas, size in
                for i in 0..<6 {
                    let y = size.height * (0.15 + 0.14 * Double(i))
                    let length = size.width * (0.35 + 0.1 * Double(i % 3))
                    let x0 = (time * 90 + Double(i) * 140).truncatingRemainder(dividingBy: size.width + length) - length
                    var path = Path()
                    path.move(to: CGPoint(x: x0, y: y))
                    path.addQuadCurve(to: CGPoint(x: x0 + length, y: y - 6),
                                      control: CGPoint(x: x0 + length * 0.5, y: y + 8))
                    canvas.stroke(path, with: .linearGradient(Gradient(colors: [theme.wind.opacity(0), theme.wind]),
                                                              startPoint: CGPoint(x: x0, y: y),
                                                              endPoint: CGPoint(x: x0 + length, y: y)),
                                  style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

private struct ClimaRehearsal: View {
    @Environment(\.theme) private var theme
    var body: some View {
        ZStack {
            ClimaSky()
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Label("Cómo funciona", systemImage: "cloud.sun.fill").symbolRenderingMode(.multicolor)
                        .font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.ink)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .glassEffect(.regular, in: .capsule)
                    Spacer()
                    Text("7 de 20").font(theme.body(.subheadline).monospacedDigit()).foregroundStyle(theme.inkSoft)
                }
                modeToggle.padding(.top, 14)
                Spacer(minLength: 20)
                sentenceText(theme, .title3).lineSpacing(5)
                Spacer(minLength: 20)
                ZStack(alignment: .leading) {
                    GustStreaks().frame(height: 120)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            SectionHeader(title: "Ráfaga · pista corta", symbol: "wind", color: theme.cue)
                            CueLadder(level: 1)
                        }
                        Text(Sample.cue).font(.system(size: 64, weight: .bold, design: .rounded)).foregroundStyle(theme.cue)
                    }
                }
                Spacer(minLength: 20)
                HStack(spacing: 10) {
                    RoundGlassButton(symbol: "pause.fill", label: "Pausa", size: 52)
                    WindView(intensity: 0.2, lines: 3).frame(height: 36)
                    RoundGlassButton(symbol: "stop.fill", label: "Terminar", size: 52)
                }
                .padding(6)
                .glassEffect(.regular, in: .capsule)
            }
            .padding(.horizontal, 22).padding(.vertical, 8)
        }
    }

    private var modeToggle: some View {
        HStack(spacing: 4) {
            Text("Con guion").padding(.horizontal, 14).padding(.vertical, 7)
                .background(Capsule().fill(theme.surface.opacity(0.8)))
            Text("De memoria").padding(.horizontal, 14).padding(.vertical, 7).foregroundStyle(theme.inkSoft)
        }
        .font(theme.body(.footnote).weight(.semibold)).foregroundStyle(theme.ink)
        .padding(3)
        .glassEffect(.regular, in: .capsule)
    }
}

private struct ClimaDashboard: View {
    @Environment(\.theme) private var theme
    var body: some View {
        ZStack {
            ClimaSky()
            ScrollView {
                VStack(spacing: 14) {
                    VStack(spacing: 0) {
                        Text("Pitch de Labkia").font(theme.title(.title2)).foregroundStyle(theme.ink)
                        Text("72%").font(.system(size: 96, weight: .thin, design: .rounded)).foregroundStyle(theme.ink)
                        Text("Mayormente despejado").font(theme.title(.title3)).foregroundStyle(theme.ink)
                        Text("Presentación el viernes · faltan 5 días").font(theme.body(.subheadline))
                            .foregroundStyle(theme.inkSoft)
                    }
                    .padding(.vertical, 8)
                    card {
                        SectionHeader(title: "Pronóstico por sección", symbol: "clock")
                        Divider().overlay(theme.line)
                        ForecastStrip(large: true)
                    }
                    card {
                        SectionHeader(title: "Ráfagas · donde te trabas", symbol: "wind")
                        Divider().overlay(theme.line)
                        gust("al oído", "Cómo funciona · oración 7", 4)
                        gust("Puedes ensayar", "Al entrar a Precios", 3)
                        gust("callado a media idea", "Cómo funciona · oración 7", 1)
                    }
                    card {
                        SectionHeader(title: "Últimos ensayos", symbol: "calendar")
                        Divider().overlay(theme.line)
                        ForEach(Sample.sessions, id: \.0) { session in
                            HStack(spacing: 12) {
                                Text(session.0).font(theme.body(.body).weight(.medium)).foregroundStyle(theme.ink)
                                    .frame(width: 48, alignment: .leading)
                                Image(systemName: session.1 <= 2 ? "sun.max.fill" : session.1 <= 5 ? "cloud.sun.fill" : "cloud.rain.fill")
                                    .symbolRenderingMode(.multicolor).frame(width: 28)
                                GeometryReader { proxy in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(theme.ink.opacity(0.08))
                                        Capsule().fill(LinearGradient(colors: [theme.wind, theme.cue], startPoint: .leading, endPoint: .trailing))
                                            .frame(width: proxy.size.width * Double(session.1) / 10)
                                    }
                                }
                                .frame(height: 6)
                                Text("\(session.1) trabas").font(theme.body(.footnote).monospacedDigit())
                                    .foregroundStyle(theme.inkSoft).frame(width: 62, alignment: .trailing)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    PrimaryButton(title: "Calentamiento para Precios", systemImage: "wind")
                }
                .padding(.horizontal, 20).padding(.vertical, 8)
            }
        }
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) { content() }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular, in: .rect(cornerRadius: 22))
    }

    private func gust(_ words: String, _ place: String, _ count: Int) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "wind").foregroundStyle(theme.cue).frame(width: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text("«\(words)»").font(theme.body(.body).weight(.semibold)).foregroundStyle(theme.ink)
                Text(place).font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
            }
            Spacer()
            Text("\(count)×").font(theme.title(.title3).monospacedDigit())
                .foregroundStyle(count >= 3 ? theme.heatStuckInk : theme.inkSoft)
        }
    }
}

// MARK: - Concepto 2 · Escenario

/// Boleto: rectángulo con muescas a los lados donde se corta.
private struct TicketShape: Shape {
    var notchAt: CGFloat = 0.62
    func path(in rect: CGRect) -> Path {
        let r: CGFloat = 14, corner: CGFloat = 22, y = rect.minY + rect.height * notchAt
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + corner, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - corner, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + corner), control: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: y - r))
        path.addArc(center: CGPoint(x: rect.maxX, y: y), radius: r, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: true)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - corner))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - corner, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + corner, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - corner), control: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: y + r))
        path.addArc(center: CGPoint(x: rect.minX, y: y), radius: r, startAngle: .degrees(90), endAngle: .degrees(-90), clockwise: true)
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + corner))
        path.addQuadCurve(to: CGPoint(x: rect.minX + corner, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        return path
    }
}

private struct EscenarioHome: View {
    @Environment(\.theme) private var theme
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Labkia").font(theme.title()).foregroundStyle(theme.ink)
                ticket
                PrimaryButton(title: "Ensayo general", systemImage: "theatermasks.fill")
                HStack(spacing: 10) {
                    secondary("Por secciones", "square.split.1x2")
                    secondary("Solo mis trabas", "wind")
                }
                Text("Otros guiones").font(theme.title(.headline)).foregroundStyle(theme.ink).padding(.top, 6)
                row("Defensa de tesis", "12 min · sin fecha")
                row("Entrevista: preséntate", "1 min · sin fecha")
            }
            .padding(.horizontal, 20).padding(.vertical, 8)
        }
        .background(Palette.paper.ignoresSafeArea())
    }

    private var ticket: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                SectionHeader(title: "Tu próxima función", symbol: "ticket.fill", color: theme.cue)
                Text("Pitch de Labkia").font(theme.title(.title2)).foregroundStyle(theme.ink)
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("5").font(.system(size: 88, weight: .bold, design: .rounded)).foregroundStyle(theme.ink)
                    Text("días para subir\nal escenario").font(theme.body(.title3)).foregroundStyle(theme.inkSoft)
                }
                Text("Viernes 4 de diciembre").font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
            }
            .padding(22)
            .frame(height: 230, alignment: .topLeading)
            Line().stroke(theme.line, style: StrokeStyle(lineWidth: 1.5, dash: [5, 6])).frame(height: 1).padding(.horizontal, 22)
            HStack {
                stat("2:41", "duración")
                stat("128", "pal/min")
                stat("72%", "listo")
            }
            .padding(.horizontal, 22).padding(.vertical, 18)
        }
        .background(TicketShape(notchAt: 230 / 312).fill(Palette.card).shadow(color: .black.opacity(0.08), radius: 16, y: 8))
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(theme.title(.title2).monospacedDigit()).foregroundStyle(theme.ink)
            Text(label).font(theme.body(.caption)).foregroundStyle(theme.inkSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func secondary(_ title: String, _ symbol: String) -> some View {
        Label(title, systemImage: symbol).font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.ink)
            .frame(maxWidth: .infinity).padding(.vertical, 13)
            .background(Palette.card, in: .capsule)
    }

    private func row(_ title: String, _ detail: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(theme.body(.body).weight(.semibold)).foregroundStyle(theme.ink)
                Text(detail).font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(theme.inkSoft)
        }
        .padding(16)
        .background(Palette.card, in: .rect(cornerRadius: 18))
    }
}

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path(); p.move(to: CGPoint(x: rect.minX, y: rect.midY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)); return p
    }
}

/// La función completa como una línea: un segmento por oración, agrupados por sección, con el punto donde vas.
private struct TalkTimeline: View {
    let current: Int
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                ForEach(0..<5, id: \.self) { s in
                    let start = Sample.sectionStarts[s]
                    let end = s + 1 < 5 ? Sample.sectionStarts[s + 1] : 20
                    HStack(spacing: 2) {
                        ForEach(start..<end, id: \.self) { i in
                            Capsule().fill(i < current ? Palette.spot : i == current ? Palette.stageInk : Palette.stageDim.opacity(0.4))
                                .frame(height: i == current ? 8 : 4)
                        }
                    }
                }
            }
            HStack {
                ForEach(0..<5, id: \.self) { s in
                    Text(Sample.sections[s].0).font(.system(.caption2, design: .rounded))
                        .foregroundStyle(s == 1 ? Palette.stageInk : Palette.stageDim).frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Oración 7 de 20, sección Cómo funciona")
    }
}

private struct EscenarioRehearsal: View {
    @Environment(\.theme) private var theme
    var body: some View {
        ZStack {
            Palette.stage
                .overlay {
                    Ellipse().fill(RadialGradient(colors: [Palette.spot.opacity(0.32), Palette.spot.opacity(0)],
                                                  center: .center, startRadius: 0, endRadius: 260))
                        .frame(width: 560, height: 520).offset(y: -40)
                }
                .clipped()
                .ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Circle().fill(Palette.spot).frame(width: 8, height: 8)
                    Text("EN ESCENA").font(.system(.caption, design: .rounded).weight(.bold)).tracking(1.2)
                    Spacer()
                    Text("02:41").font(.system(.title3, design: .rounded).weight(.semibold).monospacedDigit())
                    Text("/ 3:00").font(.system(.subheadline, design: .rounded).monospacedDigit()).foregroundStyle(Palette.stageDim)
                }
                .foregroundStyle(Palette.stageInk)
                Spacer()
                VStack(spacing: 6) {
                    Text(Sample.cue).font(.system(size: 66, weight: .bold, design: .rounded)).foregroundStyle(Palette.spot)
                    HStack(spacing: 8) {
                        Text("PISTA CORTA").font(.system(.caption, design: .rounded).weight(.bold)).tracking(1.2)
                            .foregroundStyle(Palette.stageDim)
                        CueLadder(level: 1).environment(\.theme, theme)
                    }
                }
                .padding(.bottom, 28)
                sentenceText(theme, .title2, said: Palette.stageInk, rest: Palette.stageDim)
                    .multilineTextAlignment(.center).lineSpacing(6)
                Spacer()
                TalkTimeline(current: 6)
                Text("Toca dos veces para pausar").font(.system(.caption, design: .rounded))
                    .foregroundStyle(Palette.stageDim).padding(.top, 14)
            }
            .padding(.horizontal, 22).padding(.vertical, 8)
        }
        .environment(\.colorScheme, .dark)
    }
}

/// La función como una cinta: una barra por oración (alto = fluidez) y marcas donde te trabaste.
private struct Ribbon: View {
    @Environment(\.theme) private var theme
    var body: some View {
        VStack(spacing: 8) {
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(Array(Sample.fluency.enumerated()), id: \.offset) { i, f in
                    VStack(spacing: 4) {
                        if f < 0.6 {
                            Text(i == 6 ? "1" : "2").font(.system(.caption2, design: .rounded).weight(.bold))
                                .foregroundStyle(.white).frame(width: 18, height: 18)
                                .background(Circle().fill(theme.heatStuckInk))
                        }
                        RoundedRectangle(cornerRadius: 3)
                            .fill(f < 0.6 ? theme.heatStuckInk : f < 0.85 ? theme.heatAlmost : theme.wind)
                            .frame(height: 20 + 70 * f)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 118, alignment: .bottom)
            GeometryReader { proxy in
                HStack(spacing: 0) {
                    ForEach(0..<5, id: \.self) { s in
                        let count = (s + 1 < 5 ? Sample.sectionStarts[s + 1] : 20) - Sample.sectionStarts[s]
                        Text(Sample.sectionNames[s]).font(theme.body(.caption2)).foregroundStyle(theme.inkSoft)
                            .lineLimit(1).minimumScaleFactor(0.6)
                            .frame(width: proxy.size.width * Double(count) / 20)
                    }
                }
            }
            .frame(height: 16)
        }
        .accessibilityElement()
        .accessibilityLabel("Te trabaste en la oración 7 y al entrar a Precios")
    }
}

private struct EscenarioDashboard: View {
    @Environment(\.theme) private var theme
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Ensayo general").font(theme.title()).foregroundStyle(theme.ink)
                    Text("Ensayo 6 · hoy · Pitch de Labkia").font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text("Tu función, oración por oración").font(theme.title(.headline)).foregroundStyle(theme.ink)
                    Ribbon()
                    HStack(spacing: 14) {
                        legend(theme.wind, "Fluida"); legend(theme.heatAlmost, "Dudaste"); legend(theme.heatStuckInk, "Te trabaste")
                    }
                }
                .padding(18).background(Palette.card, in: .rect(cornerRadius: 22))
                HStack(spacing: 10) {
                    tile("2:41", "duración", "meta 3:00")
                    tile("128", "pal/min", "ritmo ideal")
                    tile("2", "trabas", "antes 9")
                }
                Text("Momentos críticos").font(theme.title(.title3)).foregroundStyle(theme.ink).padding(.top, 4)
                moment(1, "Cómo funciona · oración 7", "…Labkia te sopla", "al oído", "las dos palabras…", "4 veces · necesitaste la pista media")
                moment(2, "Entrada a Precios · oración 15", "", "Puedes ensayar", "tu primer guion…", "3 veces · siempre al cambiar de sección")
            }
            .padding(.horizontal, 20).padding(.vertical, 8)
        }
        .background(Palette.paper.ignoresSafeArea())
    }

    private func legend(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 10, height: 10)
            Text(title).font(theme.body(.caption)).foregroundStyle(theme.inkSoft)
        }
    }

    private func tile(_ value: String, _ label: String, _ note: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(theme.title(.title).monospacedDigit()).foregroundStyle(theme.ink)
            Text(label).font(theme.body(.caption).weight(.semibold)).foregroundStyle(theme.ink)
            Text(note).font(theme.body(.caption2)).foregroundStyle(theme.inkSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14).background(Palette.card, in: .rect(cornerRadius: 18))
    }

    private func moment(_ n: Int, _ place: String, _ before: String, _ words: String, _ after: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text("\(n)").font(theme.body(.footnote).weight(.bold)).foregroundStyle(.white)
                    .frame(width: 24, height: 24).background(Circle().fill(theme.heatStuckInk))
                Text(place).font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.inkSoft)
            }
            Text("\(Text(before).foregroundStyle(theme.inkSoft)) \(Text(words).foregroundStyle(theme.heatStuckInk).bold()) \(Text(after).foregroundStyle(theme.inkSoft))")
                .font(theme.title(.title3).weight(.medium))
            Text(detail).font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
            Label("Ensayar este momento", systemImage: "play.fill").font(theme.body(.subheadline).weight(.semibold))
                .foregroundStyle(theme.cue)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.card, in: .rect(cornerRadius: 22))
    }
}

// MARK: - Concepto 3 · Respira

/// La esfera de aire: escucha y respira con tu voz (`intensity`); quieta con Reduce Motion.
private struct AirOrb: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var size: CGFloat = 220
    var intensity: Double = 0.3

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let time = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            let breath = 1 + 0.03 * sin(time * 1.2)
            ZStack {
                Circle().fill(Palette.orbEdge.opacity(0.35)).blur(radius: 40).scaleEffect(1.15 * breath)
                Canvas { canvas, area in
                    let center = CGPoint(x: area.width / 2, y: area.height / 2)
                    for ring in 0..<4 {
                        var path = Path()
                        for step in 0...120 {
                            let a = Double(step) / 120 * .pi * 2
                            let wobble = sin(a * 4 + time * (1.2 + Double(ring) * 0.3) + Double(ring)) * (3 + 10 * intensity)
                            let r = area.width / 2 * (0.78 + 0.07 * Double(ring)) + wobble
                            let p = CGPoint(x: center.x + cos(a) * r, y: center.y + sin(a) * r)
                            step == 0 ? path.move(to: p) : path.addLine(to: p)
                        }
                        canvas.stroke(path, with: .color(theme.wind.opacity(0.55 - Double(ring) * 0.1)), lineWidth: 1.4)
                    }
                }
                Circle()
                    .fill(RadialGradient(colors: [Palette.orbCore, Palette.orbMid, Palette.orbEdge],
                                         center: UnitPoint(x: 0.4, y: 0.35), startRadius: 2, endRadius: size * 0.42))
                    .frame(width: size * 0.72, height: size * 0.72)
                    .scaleEffect(breath)
                    .shadow(color: Palette.orbEdge.opacity(0.5), radius: 24)
            }
            .frame(width: size, height: size)
        }
        .accessibilityHidden(true)
    }
}

private struct RespiraHome: View {
    @Environment(\.theme) private var theme
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Labkia").font(theme.title(.title3)).foregroundStyle(theme.ink)
                Spacer()
                Image(systemName: "gearshape").font(.title3).foregroundStyle(theme.inkSoft)
            }
            Spacer()
            AirOrb(size: 250, intensity: 0.2)
            VStack(spacing: 8) {
                Text("Tu pitch está al 72%").font(theme.title(.title)).foregroundStyle(theme.ink)
                Text("Faltan 5 días. Hoy bastan 3 minutos\nen la entrada a Precios.").font(theme.body(.body))
                    .foregroundStyle(theme.inkSoft).multilineTextAlignment(.center)
            }
            .padding(.top, 12)
            PrimaryButton(title: "Respirar y ensayar", systemImage: "mic.fill").frame(width: 260).padding(.top, 28)
            Spacer()
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    chip("Pitch de Labkia", selected: true)
                    chip("Defensa de tesis")
                    chip("Entrevista")
                    Image(systemName: "plus").font(.subheadline.weight(.semibold)).foregroundStyle(theme.ink)
                        .frame(width: 38, height: 38).glassEffect(.regular.interactive(), in: .circle)
                }
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 8)
        .background(Palette.calm.ignoresSafeArea())
    }

    private func chip(_ title: String, selected: Bool = false) -> some View {
        Text(title).font(theme.body(.subheadline).weight(.semibold))
            .foregroundStyle(selected ? theme.background : theme.ink)
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(Capsule().fill(selected ? theme.ink : .clear))
            .glassEffect(selected ? .identity : .regular.interactive(), in: .capsule)
    }
}

private struct RespiraRehearsal: View {
    @Environment(\.theme) private var theme
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Label("De memoria", systemImage: "eye.slash").font(theme.body(.footnote).weight(.semibold))
                    .foregroundStyle(theme.ink).padding(.horizontal, 12).padding(.vertical, 7)
                    .glassEffect(.regular, in: .capsule)
                Spacer()
                Text("Cómo funciona · 7 de 20").font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
            }
            Spacer()
            AirOrb(size: 230, intensity: 0.15)
            VStack(spacing: 10) {
                Text("ibas en «…Labkia te sopla»").font(theme.body(.callout)).foregroundStyle(theme.inkSoft)
                Text(Sample.cue).font(.system(size: 60, weight: .bold, design: .rounded)).foregroundStyle(theme.cue)
                HStack(spacing: 8) {
                    Text("Pista corta").font(theme.body(.caption).weight(.semibold)).foregroundStyle(theme.inkSoft)
                    CueLadder(level: 1)
                }
            }
            .padding(.top, 8)
            Spacer()
            HStack(spacing: 34) {
                RoundGlassButton(symbol: "text.alignleft", label: "Ver guion", size: 54)
                RoundGlassButton(symbol: "stop.fill", label: "Terminar", size: 74)
                RoundGlassButton(symbol: "pause.fill", label: "Pausa", size: 54)
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 8)
        .background(Palette.calm.ignoresSafeArea())
    }
}

/// Tu guion como un recorrido: una oración por punto; los nudos son donde te trabas.
private struct PathMap: View {
    @Environment(\.theme) private var theme
    var body: some View {
        Canvas { canvas, size in
            let n = Sample.fluency.count
            func point(_ t: Double) -> CGPoint {
                CGPoint(x: size.width / 2 + sin(t * .pi * 2.5) * size.width * 0.3, y: 20 + t * (size.height - 40))
            }
            var path = Path()
            for k in 0...200 {
                let p = point(Double(k) / 200)
                k == 0 ? path.move(to: p) : path.addLine(to: p)
            }
            canvas.stroke(path, with: .color(theme.wind.opacity(0.5)), style: StrokeStyle(lineWidth: 10, lineCap: .round))
            for (i, f) in Sample.fluency.enumerated() {
                let p = point(Double(i) / Double(n - 1))
                let left = p.x > size.width / 2
                if let s = Sample.sectionStarts.firstIndex(of: i) {
                    // Hacia el centro, salvo en un nudo (ahí va su frase hacia el centro y la sección hacia afuera).
                    let outward = f < 0.6
                    let toRight = outward ? left : !left
                    canvas.draw(Text(Sample.sectionNames[s]).font(.system(.caption, design: .rounded).weight(.semibold))
                                    .foregroundStyle(theme.inkSoft),
                                at: CGPoint(x: toRight ? p.x + 18 : p.x - 18, y: p.y), anchor: toRight ? .leading : .trailing)
                }
                if f < 0.6 {
                    canvas.fill(Path(ellipseIn: CGRect(x: p.x - 13, y: p.y - 13, width: 26, height: 26)),
                                with: .color(theme.heatStuck))
                    canvas.stroke(Path(ellipseIn: CGRect(x: p.x - 13, y: p.y - 13, width: 26, height: 26)),
                                  with: .color(theme.heatStuckInk), lineWidth: 2.5)
                    canvas.draw(Text(i == 6 ? "«al oído»" : "«Puedes ensayar»").font(.system(.subheadline, design: .rounded).weight(.bold))
                                    .foregroundStyle(theme.heatStuckInk),
                                at: CGPoint(x: left ? p.x - 22 : p.x + 22, y: p.y), anchor: left ? .trailing : .leading)
                } else {
                    let r = f < 0.85 ? 6.0 : 5.0
                    canvas.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                                with: .color(f < 0.85 ? theme.heatAlmost : theme.cue))
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Recorrido del guion: nudos en «al oído» y «Puedes ensayar»")
    }
}

private struct RespiraDashboard: View {
    @Environment(\.theme) private var theme
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Tu recorrido").font(theme.title()).foregroundStyle(theme.ink)
                    Text("Dos nudos en el camino. El resto ya fluye.").font(theme.body(.body)).foregroundStyle(theme.inkSoft)
                }
                PathMap().frame(height: 380)
                    .padding(.vertical, 8)
                    .glassEffect(.regular, in: .rect(cornerRadius: 28))
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Respira aquí hoy", symbol: "wind", color: theme.cue)
                    Text("«Puedes ensayar»").font(theme.title(.title2)).foregroundStyle(theme.ink)
                    Text("La entrada a Precios. Te trabas 3 de cada 4 veces al cambiar de sección: practica el puente desde la oración anterior.")
                        .font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
                    PrimaryButton(title: "Calentamiento de 3 min", systemImage: "wind").padding(.top, 4)
                }
                .padding(20)
                .glassEffect(.regular, in: .rect(cornerRadius: 28))
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "Cada ensayo, más ligero", symbol: "chart.line.downtrend.xyaxis")
                    Chart(Sample.trend, id: \.0) { s in
                        AreaMark(x: .value("Ensayo", s.0), y: .value("Trabas", s.1)).interpolationMethod(.catmullRom)
                            .foregroundStyle(LinearGradient(colors: [theme.accent.opacity(0.6), theme.accent.opacity(0)],
                                                            startPoint: .top, endPoint: .bottom))
                        LineMark(x: .value("Ensayo", s.0), y: .value("Trabas", s.1)).interpolationMethod(.catmullRom)
                            .foregroundStyle(theme.cue).lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    }
                    .chartXScale(domain: 1...6).chartYScale(domain: 0...10)
                    .chartXAxis(.hidden).chartYAxis(.hidden).frame(height: 70)
                    Text("De 9 trabas a 2 en seis ensayos").font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
                }
                .padding(20)
                .glassEffect(.regular, in: .rect(cornerRadius: 28))
            }
            .padding(.horizontal, 20).padding(.vertical, 8)
        }
        .background(Palette.calm.ignoresSafeArea())
    }
}

// MARK: - Ícono

/// El glifo del viento de Labkia (ícono B): tres corrientes, la de arriba y la de abajo terminan en rizo.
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
