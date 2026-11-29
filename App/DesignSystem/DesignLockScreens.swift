import SwiftUI

// Pantallas de muestra para elegir dirección (LBK-017). Usan datos de muestra del pitch; se borran tras la elección,
// cuando cada pantalla real (LBK-019, LBK-032) copie su receta de DESIGN.md.

struct RehearsalMock: View {
    @Environment(\.theme) private var theme
    private let said = "Cuando te quedas callado a media idea Labkia te sopla"
    private let next = "al oído las dos palabras que siguen para que retomes sin mirar la pantalla."

    var body: some View {
        ZStack(alignment: .bottom) {
            theme.background.ignoresSafeArea()
            WindView(intensity: 0.25, style: windStyle).frame(height: 220).opacity(0.9)
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    Text("Ensayo · Pitch de Labkia").font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
                    Spacer()
                    Text("7 de 20").font(theme.body(.subheadline).monospacedDigit()).foregroundStyle(theme.inkSoft)
                }
                ProgressView(value: 7, total: 20).tint(theme.cue)
                Spacer(minLength: 10)
                Text("\(Text(said).foregroundStyle(theme.ink)) \(Text(next).foregroundStyle(theme.inkSoft.opacity(0.55)))")
                    .font(theme.title(.title).weight(.medium))
                    .lineSpacing(6)
                CueBadge(label: "Pista corta", words: "al oído")
                Spacer()
                Text("Oración anterior: «La app escucha tu voz, sigue tu texto palabra por palabra…»")
                    .font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
                PrimaryButton(title: "Terminar")
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 16)
        }
    }

    private var windStyle: WindView.Style {
        switch theme.direction { case .brisa: .currents; case .cielo: .clouds; case .papel: .strokes }
    }
}

struct DashboardMock: View {
    @Environment(\.theme) private var theme
    private let words: [(String, Int)] = [("Cuando", 0), ("te", 0), ("quedas", 0), ("callado", 1), ("a", 0), ("media", 1),
                                          ("idea", 1), ("Labkia", 0), ("te", 0), ("sopla", 2), ("al", 2), ("oído", 2),
                                          ("las", 1), ("dos", 0), ("palabras", 0), ("Puedes", 2), ("ensayar", 1), ("tu", 0),
                                          ("primer", 0), ("guion", 0), ("gratis.", 0)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Tu progreso").font(theme.title()).foregroundStyle(theme.ink)
                LabkiaCard {
                    Text("Preparación").font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
                    HStack(alignment: .firstTextBaseline) {
                        Text("72 %").font(theme.title(.largeTitle).monospacedDigit()).foregroundStyle(theme.ink)
                        Text("del guion dominado").font(theme.body()).foregroundStyle(theme.inkSoft)
                    }
                    Text("5 días para tu presentación · 3 puntos abiertos").font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
                }
                LabkiaCard {
                    Text("Dónde te trabas").font(theme.body(.headline)).foregroundStyle(theme.ink)
                    FlowWords(words: words)
                    HStack(spacing: 14) {
                        legend(0, "Dominada"); legend(1, "Casi"); legend(2, "Se traba")
                    }
                }
                LabkiaCard {
                    Text("Tus puntos de traba").font(theme.body(.headline)).foregroundStyle(theme.ink)
                    point("«al oído»", "Oración 7 · 4 trabas · necesitaste la media")
                    point("«Puedes ensayar»", "Cambio a precios · 3 trabas")
                    point("«callado a media idea»", "Oración 7 · mejora sin ayuda")
                    Text("Te trabas más al cambiar de sección: 5 de tus 8 trabas.")
                        .font(theme.body(.footnote)).foregroundStyle(theme.cue)
                }
                LabkiaCard {
                    Text("Trabas por sesión").font(theme.body(.headline)).foregroundStyle(theme.ink)
                    HStack(alignment: .bottom, spacing: 10) {
                        ForEach(Array([9, 7, 7, 5, 4, 2].enumerated()), id: \.offset) { _, value in
                            RoundedRectangle(cornerRadius: 4).fill(theme.accent).frame(height: CGFloat(value) * 9)
                        }
                    }
                    .frame(height: 90, alignment: .bottom)
                    .accessibilityLabel("Trabas por sesión: de 9 a 2 en seis sesiones")
                }
            }
            .padding(20)
        }
        .background(theme.background.ignoresSafeArea())
    }

    private func legend(_ level: Int, _ title: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3).fill(theme.heat[level]).frame(width: 14, height: 14)
            Text(title).font(theme.body(.caption)).foregroundStyle(theme.inkSoft)
        }
    }

    private func point(_ words: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(words).font(theme.body(.body).weight(.semibold)).foregroundStyle(theme.ink)
            Text(detail).font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
        }
    }
}

/// Palabras del guion como mapa de calor (la escala no depende solo del color: la leyenda y el peso de la letra).
struct FlowWords: View {
    @Environment(\.theme) private var theme
    let words: [(String, Int)]

    var body: some View {
        WrapLayout(spacing: 6) {
            ForEach(Array(words.enumerated()), id: \.offset) { _, word in
                Text(word.0)
                    .font(theme.body(.callout).weight(word.1 == 2 ? .bold : .regular))
                    .foregroundStyle(theme.ink)
                    .padding(.horizontal, 7).padding(.vertical, 3)
                    .background(theme.heat[word.1], in: .rect(cornerRadius: 6))
            }
        }
    }
}

/// Acomoda vistas en renglones (como texto).
struct WrapLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > width, x > 0 { x = 0; y += row + spacing; row = 0 }
            x += size.width + spacing
            row = max(row, size.height)
        }
        return CGSize(width: width, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += row + spacing; row = 0 }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            row = max(row, size.height)
        }
    }
}
