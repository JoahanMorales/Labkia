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

/// Inicio: la próxima presentación y cómo ensayarla.
struct HomeReference: View {
    @Environment(\.theme) private var theme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Guiones").font(theme.title()).foregroundStyle(theme.ink)
                next
                PrimaryButton(title: "Ensayar")
                HStack(spacing: 10) {
                    secondary("Por secciones")
                    secondary("Solo mis trabas")
                }
                Text("Otros guiones").font(theme.title(.headline)).foregroundStyle(theme.ink).padding(.top, 8)
                row("Defensa de tesis", "12 min")
                row("Entrevista: preséntate", "1 min")
            }
            .padding(.horizontal, 20).padding(.vertical, 8)
        }
        .background(theme.background.ignoresSafeArea())
    }

    private var next: some View {
        LabkiaCard {
            Text("Próxima presentación").font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
            Text("Pitch de Labkia").font(theme.title(.title2)).foregroundStyle(theme.ink)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("5 días").font(.system(size: 48, weight: .bold, design: .rounded)).foregroundStyle(theme.ink)
                Text("viernes 4 de diciembre").font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
            }
            Rectangle().fill(theme.line).frame(height: 1).padding(.vertical, 4)
            HStack {
                stat("2:41", "duración")
                stat("128", "palabras/min")
                stat("2", "trabas")
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(theme.title(.title3).monospacedDigit()).foregroundStyle(theme.ink)
            Text(label).font(theme.body(.caption)).foregroundStyle(theme.inkSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func secondary(_ title: String) -> some View {
        Text(title).font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.ink)
            .frame(maxWidth: .infinity).padding(.vertical, 13)
            .background(theme.surface, in: .capsule)
    }

    private func row(_ title: String, _ detail: String) -> some View {
        HStack {
            Text(title).font(theme.body(.body)).foregroundStyle(theme.ink)
            Spacer()
            Text(detail).font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(theme.inkFaint)
        }
        .padding(16)
        .background(theme.surface, in: .rect(cornerRadius: 16))
    }
}

// MARK: - Ensayo

/// Ensayo: siempre en escena oscura. La pista es lo más grande y lo único que cambia al trabarte.
struct RehearsalReference: View {
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Cómo funciona · 7 de 20").font(theme.body(.subheadline)).foregroundStyle(theme.stageDim)
                Spacer()
                Text("2:41").font(theme.title(.title3).monospacedDigit()).foregroundStyle(theme.stageInk)
                Text("/ 3:00").font(theme.body(.subheadline).monospacedDigit()).foregroundStyle(theme.stageDim)
            }
            Spacer()
            VStack(spacing: 8) {
                Text(ReferenceSample.cue).font(.system(size: 66, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.spot).minimumScaleFactor(0.5).lineLimit(2)
                HStack(spacing: 8) {
                    Text("Pista corta").font(theme.body(.footnote)).foregroundStyle(theme.stageSoft)
                    CueLadder(level: 1)
                }
            }
            .accessibilityElement(children: .combine)
            .padding(.bottom, 32)
            sentence.multilineTextAlignment(.center).lineSpacing(6)
            Spacer()
            TalkTimeline(current: 6)
            HStack(spacing: 12) {
                stageButton("Pausa")
                stageButton("Terminar")
            }
            .padding(.top, 20)
        }
        .padding(.horizontal, 22).padding(.vertical, 8)
        .background(theme.stage.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
    }

    private var sentence: Text {
        var said = AttributedString(ReferenceSample.said + " ")
        said.foregroundColor = theme.stageInk
        var rest = AttributedString(ReferenceSample.cue + " " + ReferenceSample.rest)
        rest.foregroundColor = theme.stageSoft
        return Text(said + rest).font(theme.title(.title2).weight(.medium))
    }

    private func stageButton(_ title: String) -> some View {
        Button(title) {}
            .font(theme.body(.body).weight(.semibold)).foregroundStyle(theme.stageInk)
            .frame(maxWidth: .infinity).padding(.vertical, 14)
            .background(theme.stageInk.opacity(0.1), in: .capsule)
    }
}

/// La presentación completa: un segmento por oración, agrupados por sección, con el punto donde vas.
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
                    tile("128", "palabras/min", "")
                    tile("2", "trabas", "9 en el primero")
                }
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
            if !note.isEmpty {
                Text(note).font(theme.body(.caption2)).foregroundStyle(theme.inkSoft)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 86, alignment: .topLeading)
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
