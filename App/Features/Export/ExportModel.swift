import CoreTransferable
import Foundation
import LabkiaCore
import OSLog
import UniformTypeIdentifiers

/// "Ayudar a mejorar Labkia" (LBK-035, `docs/data/DATA.md` §3.4): con el interruptor encendido, cada sesión se puede
/// compartir como línea de tiempo redactada. La redacción vive en `LabkiaCore` (`TimelineExporter`); aquí solo se
/// lista y se escribe el archivo cuando el usuario elige a dónde mandarlo. Nada sale del teléfono sin la hoja de
/// compartir del sistema.
@MainActor @Observable
final class ExportModel {
    /// Clave del interruptor en `UserDefaults`. Apagado por defecto.
    nonisolated static let consentKey = "labkia.helpImprove"

    struct Row: Identifiable, Equatable {
        let session: Session
        let scriptTitle: String
        var id: UUID { session.id }
    }

    private(set) var rows: [Row] = []
    private(set) var loaded = false
    let store: any EventStore
    private let defaults: UserDefaults
    private let log = Logger(subsystem: "com.labkia.app", category: "Export")

    var consent: Bool {
        didSet { defaults.set(consent, forKey: Self.consentKey) }
    }

    init(store: any EventStore, defaults: UserDefaults = .standard) {
        self.store = store
        self.defaults = defaults
        consent = defaults.bool(forKey: Self.consentKey)
    }

    func load() async {
        do {
            let titles = Dictionary(try await store.scripts().map { ($0.id, $0.title) }, uniquingKeysWith: { a, _ in a })
            rows = try await TimelineExporter.exportableSessions(store: store).map {
                Row(session: $0, scriptTitle: titles[$0.scriptID] ?? String(localized: "Guion"))
            }
        } catch {
            log.error("load: \(error.localizedDescription, privacy: .public)")
            rows = []
        }
        loaded = true
    }

    /// El archivo de una sesión; se redacta y se escribe solo al compartir, y con el interruptor tal como está al mostrarla (apagado, la lista ni se muestra).
    func file(for row: Row) -> TimelineExportFile {
        TimelineExportFile(store: store, sessionID: row.session.id, consent: consent)
    }

    static func modeName(_ mode: SessionMode) -> String {
        switch mode {
        case .ensayo: String(localized: "Ensayo")
        case .loDificil: String(localized: "Lo difícil")
        case .calentamiento: String(localized: "Calentamiento")
        case .ensayoGeneral: String(localized: "Ensayo general")
        case .demostracion: String(localized: "Demostración")
        }
    }
}

/// Una sesión redactada como archivo JSON para la hoja de compartir.
struct TimelineExportFile: Transferable, Sendable {
    let store: any EventStore
    let sessionID: UUID
    let consent: Bool

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { file in
            do {
                let export = try await TimelineExporter.export(sessionID: file.sessionID, store: file.store,
                                                               consent: file.consent)
                let directory = URL.temporaryDirectory.appending(path: "LineasDeTiempo", directoryHint: .isDirectory)
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                // El nombre no lleva ids del teléfono ni fechas: solo el id al azar de la exportación.
                let url = directory.appending(path: "labkia-linea-\(export.exportID.uuidString.prefix(8).lowercased()).json")
                try TimelineExporter.encode(export).write(to: url, options: [.atomic, .completeFileProtection])
                return SentTransferredFile(url)
            } catch {
                Logger(subsystem: "com.labkia.app", category: "Export")
                    .error("share: \(String(describing: error), privacy: .public)")
                throw error
            }
        }
    }
}
