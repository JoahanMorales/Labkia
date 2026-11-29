import SwiftUI

// Pantallas de referencia de la dirección Escenario (design lock LBK-017). Usan datos de muestra del pitch. Las
// pantallas reales copian su receta de DESIGN.md: inicio (LBK-018), ensayo (LBK-019) y tablero (LBK-032); cuando
// las tres existan, este archivo se borra.

enum ReferenceSample {
    static let said = "Cuando te quedas callado a media idea Labkia te sopla"
    static let cue = "al oído"
    static let rest = "las dos palabras que siguen para que retomes sin mirar la pantalla."
    static let sectionStarts = [0, 3, 9, 14, 17]
    static let sectionNames = ["Problema", "Cómo funciona", "Ventaja", "Precios", "Cierre"]
    static let sectionShortNames = ["Problema", "Cómo", "Ventaja", "Precios", "Cierre"]
    /// Fluidez por oración (0–1): bajo = te trabaste.
    static let fluency: [Double] = [1, 1, 0.9, 0.95, 0.9, 1, 0.45, 0.8, 0.9, 1, 0.9, 0.95, 0.85, 1, 0.3, 0.7, 0.85, 0.9, 1, 0.95]
}

// MARK: - Inicio

/// Inicio: el boleto de tu próxima función y tres formas de ensayar.
struct HomeReference: View {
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
        .background(theme.background.ignoresSafeArea())
    }

    private var ticket: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Label("TU PRÓXIMA FUNCIÓN", systemImage: "ticket.fill")
                    .font(theme.body(.caption).weight(.semibold)).tracking(0.6).foregroundStyle(theme.cue)
                Text("Pitch de Labkia").font(theme.title(.title2)).foregroundStyle(theme.ink)
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("5").font(.system(size: 88, weight: .bold, design: .rounded)).foregroundStyle(theme.ink)
                    Text("días para subir\nal escenario").font(theme.body(.title3)).foregroundStyle(theme.inkSoft)
                }
                Text("Viernes 4 de diciembre").font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(TicketHalf(top: true).fill(theme.surface))
            DashedLine().stroke(theme.line, style: StrokeStyle(lineWidth: 1.5, dash: [5, 6])).frame(height: 1)
                .padding(.horizontal, 22)
                .background(theme.surface.padding(.horizontal, 14))
            HStack {
                stat("2:41", "duración")
                stat("128", "pal/min")
                stat("72%", "listo")
            }
            .padding(.horizontal, 22).padding(.vertical, 18)
            .background(TicketHalf(top: false).fill(theme.surface))
        }
        .compositingGroup()
        .shadow(color: theme.shadow, radius: 16, y: 8)
        .accessibilityElement(children: .combine)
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
            .background(theme.surface, in: .capsule)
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
        .background(theme.surface, in: .rect(cornerRadius: 18))
    }
}

/// Media de un boleto: esquinas redondeadas por fuera y media muesca en cada lado donde se corta.
struct TicketHalf: Shape {
    let top: Bool
    var notch: CGFloat = 14
    var corner: CGFloat = 22

    func path(in rect: CGRect) -> Path {
        let r = notch, c = corner
        var path = Path()
        if top {
            path.move(to: CGPoint(x: rect.minX + c, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - c, y: rect.minY))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + c), control: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
            path.addArc(center: CGPoint(x: rect.maxX, y: rect.maxY), radius: r, startAngle: .degrees(-90),
                        endAngle: .degrees(-180), clockwise: true)
            path.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
            path.addArc(center: CGPoint(x: rect.minX, y: rect.maxY), radius: r, startAngle: .degrees(0),
                        endAngle: .degrees(-90), clockwise: true)
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + c))
            path.addQuadCurve(to: CGPoint(x: rect.minX + c, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        } else {
            path.move(to: CGPoint(x: rect.minX, y: rect.minY + r))
            path.addArc(center: CGPoint(x: rect.minX, y: rect.minY), radius: r, startAngle: .degrees(90),
                        endAngle: .degrees(0), clockwise: true)
            path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
            path.addArc(center: CGPoint(x: rect.maxX, y: rect.minY), radius: r, startAngle: .degrees(180),
                        endAngle: .degrees(90), clockwise: true)
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - c))
            path.addQuadCurve(to: CGPoint(x: rect.maxX - c, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + c, y: rect.maxY))
            path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - c), control: CGPoint(x: rect.minX, y: rect.maxY))
        }
        path.closeSubpath()
        return path
    }
}

struct DashedLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

// MARK: - Ensayo

/// Ensayo: siempre en escena oscura con foco. La pista es lo más grande y lo único que cambia al trabarte.
struct RehearsalReference: View {
    @Environment(\.theme) private var theme

    var body: some View {
        ZStack {
            theme.stage
                .overlay {
                    Ellipse().fill(RadialGradient(colors: [theme.spot.opacity(0.2), theme.spot.opacity(0)],
                                                  center: .center, startRadius: 0, endRadius: 240))
                        .frame(width: 520, height: 440).offset(y: -130)
                }
                .clipped()
                .ignoresSafeArea()
                .accessibilityHidden(true)
            VStack(spacing: 0) {
                HStack {
                    Circle().fill(theme.spot).frame(width: 8, height: 8)
                    Text("EN ESCENA").font(theme.body(.caption).weight(.bold)).tracking(1.2)
                    Spacer()
                    Text("02:41").font(theme.title(.title3).monospacedDigit())
                    Text("/ 3:00").font(theme.body(.subheadline).monospacedDigit()).foregroundStyle(theme.stageDim)
                }
                .foregroundStyle(theme.stageInk)
                Spacer()
                VStack(spacing: 6) {
                    Text(ReferenceSample.cue).font(.system(size: 66, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.spot).minimumScaleFactor(0.5).lineLimit(2)
                    HStack(spacing: 8) {
                        Text("PISTA CORTA").font(theme.body(.caption).weight(.bold)).tracking(1.2)
                            .foregroundStyle(theme.stageSoft)
                        CueLadder(level: 1)
                    }
                }
                .accessibilityElement(children: .combine)
                .padding(.bottom, 28)
                sentence.multilineTextAlignment(.center).lineSpacing(6)
                Spacer()
                TalkTimeline(current: 6)
                Text("Toca dos veces para pausar").font(theme.body(.caption))
                    .foregroundStyle(theme.stageDim).padding(.top, 14)
            }
            .padding(.horizontal, 22).padding(.vertical, 8)
        }
        .environment(\.colorScheme, .dark)
    }

    private var sentence: Text {
        var said = AttributedString(ReferenceSample.said + " ")
        said.foregroundColor = theme.stageInk
        var rest = AttributedString(ReferenceSample.cue + " " + ReferenceSample.rest)
        rest.foregroundColor = theme.stageSoft
        return Text(said + rest).font(theme.title(.title2).weight(.medium))
    }
}

/// La función completa: un segmento por oración, agrupados por sección, con el punto donde vas.
struct TalkTimeline: View {
    @Environment(\.theme) private var theme
    let current: Int

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                ForEach(0..<5, id: \.self) { s in
                    let start = ReferenceSample.sectionStarts[s]
                    let end = s + 1 < 5 ? ReferenceSample.sectionStarts[s + 1] : 20
                    HStack(spacing: 2) {
                        ForEach(start..<end, id: \.self) { i in
                            Capsule().fill(i < current ? theme.spot : i == current ? theme.stageInk : theme.stageDim.opacity(0.4))
                                .frame(height: i == current ? 8 : 4)
                        }
                    }
                }
            }
            HStack {
                ForEach(0..<5, id: \.self) { s in
                    Text(ReferenceSample.sectionShortNames[s]).font(theme.body(.caption2))
                        .foregroundStyle(s == 1 ? theme.stageInk : theme.stageDim).frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Oración \(current + 1) de 20, sección Cómo funciona")
    }
}

// MARK: - Tablero

/// Tablero: el último ensayo oración por oración, sus números y dónde te trabaste.
struct DashboardReference: View {
    @Environment(\.theme) private var theme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Último ensayo").font(theme.title()).foregroundStyle(theme.ink)
                    Text("Hoy · Pitch de Labkia · ensayo 6").font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
                }
                LabkiaCard {
                    Text("Por oración").font(theme.title(.headline)).foregroundStyle(theme.ink)
                    Ribbon()
                    HStack(spacing: 14) {
                        legend(theme.heatFluent, "Fluida"); legend(theme.heatAlmost, "Dudaste"); legend(theme.heatStuckInk, "Te trabaste")
                    }
                }
                HStack(spacing: 10) {
                    tile("2:41", "duración", "meta 3:00")
                    tile("128", "palabras/min", "promedio")
                    tile("2", "trabas", "eran 9")
                }
                .fixedSize(horizontal: false, vertical: true)
                Text("Dónde te trabaste").font(theme.title(.title3)).foregroundStyle(theme.ink).padding(.top, 4)
                moment(1, "Cómo funciona · oración 7", "…Labkia te sopla", "al oído", "las dos palabras…",
                       "4 veces · necesitaste la pista media")
                moment(2, "Precios · oración 15", "", "Puedes ensayar", "tu primer guion…",
                       "3 veces · al empezar la sección")
            }
            .padding(.horizontal, 20).padding(.vertical, 8)
        }
        .background(theme.background.ignoresSafeArea())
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
            Text(label).font(theme.body(.caption)).foregroundStyle(theme.inkSoft)
            Text(note).font(theme.body(.caption2)).foregroundStyle(theme.inkSoft)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(14).background(theme.surface, in: .rect(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }

    private func moment(_ n: Int, _ place: String, _ before: String, _ words: String, _ after: String,
                        _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text("\(n)").font(theme.body(.footnote).weight(.bold)).foregroundStyle(theme.surface)
                    .frame(width: 22, height: 22).background(Circle().fill(theme.heatStuckInk))
                Text(place).font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
            }
            Text("\(Text(before.isEmpty ? "" : before + " ").foregroundStyle(theme.inkSoft))\(Text(words).foregroundStyle(theme.heatStuckInk).bold()) \(Text(after).foregroundStyle(theme.inkSoft))")
                .font(theme.title(.title3).weight(.medium))
            Text(detail).font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
            Button("Practicar") {}.font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.cue)
                .padding(.horizontal, 16).padding(.vertical, 8)
                .background(theme.cueGlow, in: .capsule)
                .padding(.top, 2)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface, in: .rect(cornerRadius: theme.cornerRadius))
    }
}

/// El ensayo como una cinta: una barra por oración (alto = fluidez), numeradas donde te trabaste.
struct Ribbon: View {
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 8) {
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(Array(ReferenceSample.fluency.enumerated()), id: \.offset) { i, f in
                    VStack(spacing: 4) {
                        if f < 0.6 {
                            Text(i == 6 ? "1" : "2").font(theme.body(.caption2).weight(.bold))
                                .foregroundStyle(theme.surface).frame(width: 18, height: 18)
                                .background(Circle().fill(theme.heatStuckInk))
                        } else if f < 0.85 {
                            Circle().fill(theme.heatAlmost).frame(width: 6, height: 6)
                        }
                        RoundedRectangle(cornerRadius: 3)
                            .fill(f < 0.6 ? theme.heatStuckInk : f < 0.85 ? theme.heatAlmost : theme.heatFluent)
                            .frame(height: 20 + 70 * f)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 118, alignment: .bottom)
            GeometryReader { proxy in
                HStack(spacing: 0) {
                    ForEach(0..<5, id: \.self) { s in
                        let count = (s + 1 < 5 ? ReferenceSample.sectionStarts[s + 1] : 20) - ReferenceSample.sectionStarts[s]
                        Text(ReferenceSample.sectionNames[s]).font(theme.body(.caption2)).foregroundStyle(theme.inkSoft)
                            .lineLimit(1).minimumScaleFactor(0.6)
                            .frame(width: proxy.size.width * Double(count) / 20)
                    }
                }
            }
            .frame(height: 16)
        }
        .accessibilityElement()
        .accessibilityLabel("Te trabaste en la oración 7 y al empezar Precios")
    }
}
