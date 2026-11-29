import Foundation

/// Versión del esquema de los registros guardados (`docs/data/DATA.md` §1.7). Solo crece: un campo nuevo
/// sube la versión; nunca se renombra ni se cambia el tipo de un campo existente.
public let currentSchemaVersion = 1

/// Ids UUIDv7 generados en el teléfono: ordenados por tiempo y únicos entre dispositivos, para mezclar
/// respaldos e iCloud sin conflictos (`docs/data/DATA.md` §1.6).
public enum RecordID {
    /// Un id para un registro creado en `date`.
    public static func make<R: RandomNumberGenerator>(at date: Date, using generator: inout R) -> UUID {
        // RFC 9562: 48 bits de milisegundos Unix, versión 7, 12 bits aleatorios, variante 10, 62 bits aleatorios.
        // Milisegundo redondeado al más cercano: dos instantes a 1 ms de distancia nunca caen en el mismo.
        let milliseconds = UInt64(max(0, (date.timeIntervalSince1970 * 1000).rounded()))
        let randomA = generator.next()
        let randomB = generator.next()
        var bytes = [UInt8](repeating: 0, count: 16)
        for i in 0..<6 { bytes[i] = UInt8(truncatingIfNeeded: milliseconds >> UInt64(8 * (5 - i))) }
        bytes[6] = 0x70 | UInt8(truncatingIfNeeded: (randomA >> 8) & 0x0F)
        bytes[7] = UInt8(truncatingIfNeeded: randomA)
        bytes[8] = 0x80 | UInt8(truncatingIfNeeded: (randomB >> 56) & 0x3F)
        for i in 9..<16 { bytes[i] = UInt8(truncatingIfNeeded: randomB >> UInt64(8 * (15 - i))) }
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }

    /// Un id con la hora del reloj dado y aleatoriedad del sistema.
    public static func make(clock: some LabkiaClock) -> UUID {
        var generator = SystemRandomNumberGenerator()
        return make(at: clock.now, using: &generator)
    }
}
