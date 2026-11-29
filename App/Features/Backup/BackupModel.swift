import CoreTransferable
import Foundation
import LabkiaCore
import OSLog
import UniformTypeIdentifiers

/// "Exportar todo" y "Restaurar" (LBK-038, `docs/data/DATA.md` §3.3). La lógica vive en `LabkiaCore`
/// (`BackupArchive`, `RecordMerger`); aquí solo se escribe y se lee el archivo.
@MainActor @Observable
final class BackupModel {
    enum Phase: Equatable {
        case idle
        case restoring
        case restored(RestoreSummary)
        case failed(String)
    }

    private(set) var phase: Phase = .idle
    let store: any EventStore
    private let now: @Sendable () -> Date
    private let log = Logger(subsystem: "com.labkia.app", category: "Backup")

    init(store: any EventStore, now: @escaping @Sendable () -> Date = Date.init) {
        self.store = store
        self.now = now
    }

    /// El archivo que se comparte; se escribe cuando el usuario elige a dónde mandarlo.
    var exportFile: BackupFile { BackupFile(store: store, now: now) }

    /// Restaura desde un archivo elegido en Archivos.
    func restore(from url: URL) async {
        phase = .restoring
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            let archive = try BackupArchive.decode(data)
            let summary = try await RecordMerger.restore(archive, into: store)
            phase = .restored(summary)
        } catch let error as BackupError {
            log.error("restore: \(String(describing: error), privacy: .public)")
            phase = .failed(Self.message(for: error))
        } catch {
            log.error("restore: \(error.localizedDescription, privacy: .public)")
            phase = .failed(String(localized: "No pudimos leer ese archivo. Tus datos de este iPhone no cambiaron."))
        }
    }

    func dismiss() { phase = .idle }

    /// El resumen de lo que se agregó, en una frase.
    static func describe(_ summary: RestoreSummary) -> String {
        if summary.isEmpty {
            return String(localized: "Ya tenías todo lo de este respaldo. No se agregó nada ni se duplicó nada.")
        }
        var parts: [String] = []
        func count(_ n: Int, _ one: String, _ many: String) {
            if n > 0 { parts.append("\(n) \(n == 1 ? one : many)") }
        }
        count(summary.scriptsAdded, String(localized: "guion"), String(localized: "guiones"))
        count(summary.versionsAdded, String(localized: "versión de guion"), String(localized: "versiones de guion"))
        count(summary.sessionsAdded, String(localized: "sesión"), String(localized: "sesiones"))
        count(summary.recordsAdded, String(localized: "registro de ensayo"), String(localized: "registros de ensayo"))
        let added = parts.formatted(.list(type: .and))
        if summary.alreadyPresent > 0 {
            return String(localized: "Se agregó: \(added). \(summary.alreadyPresent) que ya tenías no se duplicaron.")
        }
        return String(localized: "Se agregó: \(added).")
    }

    static func message(for error: BackupError) -> String {
        switch error {
        case .notABackup:
            String(localized: "Ese archivo no es un respaldo de Labkia.")
        case .newerFormat:
            String(localized: "Ese respaldo es de una versión más nueva de Labkia. Actualiza la app y vuelve a intentarlo.")
        case .damaged:
            String(localized: "El respaldo está dañado. Tus datos de este iPhone no cambiaron.")
        }
    }
}

/// Todos los datos del usuario como archivo JSON para la hoja de compartir.
struct BackupFile: Transferable, Sendable {
    let store: any EventStore
    let now: @Sendable () -> Date

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { file in
            let date = file.now()
            let archive = try await BackupArchive.export(from: file.store, at: date)
            let directory = URL.temporaryDirectory.appending(path: "Respaldo", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appending(path: BackupArchive.suggestedFileName(at: date))
            try archive.encoded().write(to: url, options: [.atomic, .completeFileProtection])
            return SentTransferredFile(url)
        }
    }
}
