import LabkiaCore
import SwiftUI

/// Marcador de posición: el design lock (LBK-017) lo reemplaza por la navegación con Guiones, Progreso y Ajustes.
struct RootView: View {
    var body: some View {
        ContentUnavailableView {
            Label {
                Text("root.title", tableName: "Root")
            } icon: {
                Image(systemName: "wind")
            }
        } description: {
            Text("root.tagline", tableName: "Root")
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    RootView()
}
