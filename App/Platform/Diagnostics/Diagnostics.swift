import Foundation
import MetricKit
import OSLog

/// Registro por categoría (LBK-043). Nunca se escribe texto del usuario (guion, palabras dichas) en los registros:
/// solo eventos, tiempos y posiciones.
enum Log {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.labkia.app"
    static let audio = Logger(subsystem: subsystem, category: "audio")
    static let speech = Logger(subsystem: subsystem, category: "voz")
    static let engine = Logger(subsystem: subsystem, category: "motor")
    static let storage = Logger(subsystem: subsystem, category: "almacenamiento")
    static let sync = Logger(subsystem: subsystem, category: "sincronizacion")
}

/// Signposts para medir en Instruments (docs/infra/INFRA.md §2.11 y §2.13): decisión → primer sonido de la pista y
/// cada guardado del diario. En la lista de comprobación se anota la latencia real (meta < 150 ms).
enum Signposts {
    static let cue = OSSignposter(subsystem: Bundle.main.bundleIdentifier ?? "com.labkia.app", category: "pista")
    static let journal = OSSignposter(subsystem: Bundle.main.bundleIdentifier ?? "com.labkia.app", category: "diario")

    /// Envuelve el trabajo entre la decisión de dar pista y el inicio del sonido.
    static func measureCue<T>(_ work: () async throws -> T) async rethrows -> T {
        let state = cue.beginInterval("decision-a-sonido")
        defer { cue.endInterval("decision-a-sonido", state) }
        return try await work()
    }

    /// Envuelve un guardado del diario.
    static func measureSave<T>(_ work: () async throws -> T) async rethrows -> T {
        let state = journal.beginInterval("guardar-bloque")
        defer { journal.endInterval("guardar-bloque", state) }
        return try await work()
    }
}

/// Recibe los reportes de MetricKit (fallos, cuelgues, energía) y los guarda en el teléfono, en
/// Application Support/Labkia/Diagnostics, para que entren en "Exportar todo" (LBK-038). Sin terceros ni red.
final class DiagnosticsCollector: NSObject, MXMetricManagerSubscriber, @unchecked Sendable {
    static let shared = DiagnosticsCollector()
    static var directory: URL {
        URL.applicationSupportDirectory.appending(path: "Labkia/Diagnostics", directoryHint: .isDirectory)
    }

    /// Se llama una vez al abrir la app.
    func start() {
        MXMetricManager.shared.add(self)
    }

    func didReceive(_ payloads: [MXMetricPayload]) {
        for payload in payloads { save(payload.jsonRepresentation(), prefix: "metricas") }
    }

    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        for payload in payloads { save(payload.jsonRepresentation(), prefix: "diagnostico") }
    }

    private func save(_ data: Data, prefix: String) {
        do {
            try FileManager.default.createDirectory(at: Self.directory, withIntermediateDirectories: true)
            let name = "\(prefix)-\(Int(Date().timeIntervalSince1970)).json"
            try data.write(to: Self.directory.appending(path: name), options: .atomic)
            Log.storage.info("MetricKit guardó \(name, privacy: .public)")
        } catch {
            Log.storage.error("MetricKit no pudo guardar: \(error.localizedDescription, privacy: .public)")
        }
    }
}
