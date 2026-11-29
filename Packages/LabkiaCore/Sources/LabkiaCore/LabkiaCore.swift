import Foundation

/// Datos del paquete que cada sesión guarda en su contexto (`docs/data/DATA.md` §2),
/// para saber con qué versión del motor se tomó cada decisión.
public enum LabkiaCore {
    /// Versión del motor de decisión. Sube cuando cambia el comportamiento de cualquier regla.
    public static let engineVersion = "0.1.0"
}
