import AVFoundation
import Foundation
import LabkiaCore

/// La voz del propio usuario para las pistas (LBK-066): un audio por oración grabado al leer el guion, con el segundo
/// en que empieza cada palabra, en el mismo formato que el audio sintetizado (`SegmentAudio`).
/// Vive solo en el teléfono, en Application Support, con protección de archivo completa y fuera de los respaldos.
struct RecordedVoiceStore: Sendable {
    let directory: URL

    init(directory: URL = RecordedVoiceStore.defaultDirectory) {
        self.directory = directory
    }

    static var defaultDirectory: URL {
        URL.applicationSupportDirectory.appending(path: "Labkia/mi-voz", directoryHint: .isDirectory)
    }

    private func audioURL(_ stableID: String) -> URL { directory.appending(path: "\(stableID).caf") }
    private func indexURL(_ stableID: String) -> URL { directory.appending(path: "\(stableID).json") }
    private func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) }

    func has(_ stableID: String) -> Bool { exists(audioURL(stableID)) && exists(indexURL(stableID)) }

    /// Guarda la grabación de una oración: mueve el audio y escribe sus tiempos por palabra. Una toma nueva de la
    /// misma oración reemplaza a la anterior.
    func save(stableID: String, audio source: URL, wordStartTimes: [Double]) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: directory, withIntermediateDirectories: true,
                               attributes: [.protectionKey: FileProtectionType.complete])
        var folder = directory
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)

        let audio = audioURL(stableID)
        try? fm.removeItem(at: audio)
        try fm.moveItem(at: source, to: audio)
        try? fm.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: audio.path(percentEncoded: false))
        let index = SegmentAudio(segmentStableID: stableID, fileName: audio.lastPathComponent, wordStartTimes: wordStartTimes)
        try JSONEncoder().encode(index).write(to: indexURL(stableID), options: [.atomic, .completeFileProtection])
    }

    /// Las oraciones que tienen grabación.
    func recordedIDs() -> Set<String> {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false))) ?? []
        let ids = names.filter { $0.hasSuffix(".caf") }.map { String($0.dropLast(4)) }
        return Set(ids.filter(has))
    }

    /// Descarta las grabaciones de oraciones que ya no existen en ningún guion (al editar una oración cambia su id).
    func prune(keeping stableIDs: Set<String>) {
        for id in recordedIDs().subtracting(stableIDs) { remove(id) }
    }

    /// Descarta la grabación de una oración.
    func remove(_ stableID: String) {
        try? FileManager.default.removeItem(at: audioURL(stableID))
        try? FileManager.default.removeItem(at: indexURL(stableID))
    }

    /// «Borrar mi voz»: elimina todas las grabaciones.
    func deleteAll() {
        let fm = FileManager.default
        for name in (try? fm.contentsOfDirectory(atPath: directory.path(percentEncoded: false))) ?? [] {
            try? fm.removeItem(at: directory.appending(path: name))
        }
    }
}
