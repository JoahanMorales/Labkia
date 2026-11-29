import Foundation

/// La única fuente de hora del núcleo. Ninguna prueba usa la hora real (IDEA §12).
/// Se llama `LabkiaClock` y no `Clock` para no chocar con `Swift.Clock` de la biblioteca estándar.
public protocol LabkiaClock: Sendable {
    /// Hora de pared en UTC (para fechas de sesiones y registros).
    var now: Date { get }
}

/// La hora real del sistema. La usa la app; las pruebas usan `ManualClock`.
public struct SystemClock: LabkiaClock {
    public init() {}
    public var now: Date { Date() }
}

/// Un reloj que solo avanza cuando se le pide. Lo usan las pruebas, `Replay` y el modo demostración.
/// `@unchecked Sendable`: el estado mutable está protegido por `lock` (el paquete soporta macOS 14,
/// donde `Synchronization.Mutex` no existe).
public final class ManualClock: LabkiaClock, @unchecked Sendable {
    private let lock = NSLock()
    private var current: Date

    public init(start: Date = Date(timeIntervalSince1970: 1_798_000_000)) {
        current = start
    }

    public var now: Date {
        lock.lock(); defer { lock.unlock() }
        return current
    }

    /// Avanza el reloj `seconds` segundos.
    public func advance(by seconds: TimeInterval) {
        lock.lock(); defer { lock.unlock() }
        current = current.addingTimeInterval(seconds)
    }

    /// Fija la hora exacta (útil al reproducir una línea de tiempo).
    public func set(_ date: Date) {
        lock.lock(); defer { lock.unlock() }
        current = date
    }
}
