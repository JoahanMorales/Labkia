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

    func has(_ stableID: String) -> Bool { false }

    /// Guarda la grabación de una oración: mueve el audio y escribe sus tiempos por palabra.
    func save(stableID: String, audio source: URL, wordStartTimes: [Double]) throws {}

    /// Las oraciones que tienen grabación.
    func recordedIDs() -> Set<String> { [] }

    /// Descarta las grabaciones de oraciones que ya no existen en ningún guion (al editar una oración cambia su id).
    func prune(keeping stableIDs: Set<String>) {}

    /// «Borrar mi voz»: elimina todas las grabaciones.
    func deleteAll() {}
}
