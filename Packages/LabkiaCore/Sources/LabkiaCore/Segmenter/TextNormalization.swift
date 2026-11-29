import Foundation

/// Normalización compartida por el segmentador y el alineador (IDEA §5.1): minúsculas, sin acentos ni
/// puntuación. La ñ se conserva porque es una letra, no un acento. Debe ser idéntica en ambos lados.
public enum TextNormalization {
    /// Una palabra normalizada; vacía si el token era solo puntuación.
    public static func normalize(_ token: String) -> String {
        var out = String.UnicodeScalarView()
        var previous: Unicode.Scalar?
        for scalar in token.lowercased().decomposedStringWithCanonicalMapping.unicodeScalars {
            if (0x0300...0x036F).contains(scalar.value) {
                // Marca combinante: solo la tilde sobre la n se queda (ñ); los acentos se van.
                if scalar.value == 0x0303, previous == "n", !out.isEmpty {
                    out.removeLast()
                    out.append("ñ")
                }
                continue
            }
            previous = scalar
            if ("a"..."z").contains(scalar) || ("0"..."9").contains(scalar) || scalar == "ñ" {
                out.append(scalar)
            }
        }
        return String(out)
    }

    /// Las palabras normalizadas de un texto, sin las vacías.
    public static func words(in text: String) -> [String] {
        text.split(whereSeparator: \.isWhitespace).map { normalize(String($0)) }.filter { !$0.isEmpty }
    }

    /// FNV-1a de 64 bits en hexadecimal: estable entre ejecuciones y plataformas (a diferencia de `hashValue`).
    static func stableHash(_ text: String) -> String {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01B3
        }
        let hex = String(hash, radix: 16)
        return String(repeating: "0", count: 16 - hex.count) + hex
    }
}
