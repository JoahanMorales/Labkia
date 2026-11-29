import SwiftUI

/// Tarjeta base de todas las pantallas.
struct LabkiaCard<Content: View>: View {
    @Environment(\.theme) private var theme
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.surface, in: .rect(cornerRadius: theme.direction == .papel ? 10 : 20))
    }
}

/// Insignia de la pista activa ("Pista corta", "Pista media", "Pista larga", "Pista anticipada").
struct CueBadge: View {
    @Environment(\.theme) private var theme
    let label: String
    let words: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "wind")
            Text(label).fontWeight(.semibold)
            Text("«\(words)»").italic()
        }
        .font(theme.body(.callout))
        .foregroundStyle(theme.cue)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(theme.accent.opacity(0.45), in: .capsule)
        .accessibilityElement(children: .combine)
    }
}

/// Botón principal.
struct PrimaryButton: View {
    @Environment(\.theme) private var theme
    let title: String
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            Text(title).font(theme.body(.headline)).frame(maxWidth: .infinity).padding(.vertical, 14)
        }
        .foregroundStyle(theme.background)
        .background(theme.ink, in: .rect(cornerRadius: theme.direction == .papel ? 10 : 16))
    }
}
