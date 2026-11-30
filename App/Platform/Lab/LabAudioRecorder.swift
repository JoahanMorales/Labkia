#if LABKIA_LAB
// Modo laboratorio (LBK-040, docs/data/DATA.md §2): SOLO en builds de desarrollo (condición LABKIA_LAB en Debug).
// Graba en AAC el audio de los ensayos de Joahan y Cristopher, junto al diario de la sesión, para regenerar líneas de
// tiempo si cambian el tamaño de bloque, el reconocedor o las señales del modelo, y para etiquetar con precisión.
// La pantalla muestra un aviso rojo visible mientras graba ("Grabando audio · laboratorio") y se activa por sesión.
// Nunca existe en Release ni en TestFlight: scripts/check-privacy.sh exige este #if en todo App/Platform/Lab/.
// Blindaje (LBK-057): la carpeta y cada archivo van cifrados por iOS con el teléfono bloqueado (protección de datos
// `completeUnlessOpen`: se puede terminar de escribir si se bloquea a mitad de un ensayo, pero nadie puede abrirlo
// bloqueado), fuera de los respaldos de iCloud y de la computadora, y se borran solos a los 7 días o al exportarlos.
// Ningún código de red los toca: solo salen por la hoja de compartir, a mano.
import AVFoundation
import Foundation

/// Graba los búferes que reenvía `EngineAudioInput` (mismo mecanismo que el reconocedor). Escribe fuera del hilo de
/// audio: el reenvío solo encola. `@unchecked Sendable`: el archivo solo lo toca la tarea de escritura.
final class LabAudioRecorder: @unchecked Sendable {
    static var directory: URL {
        URL.applicationSupportDirectory.appending(path: "Labkia/Lab", directoryHint: .isDirectory)
    }

    private let input: AsyncStream<LabBuffer>
    private let continuation: AsyncStream<LabBuffer>.Continuation
    private var writer: Task<URL?, Never>?

    init() {
        (input, continuation) = AsyncStream.makeStream(of: LabBuffer.self, bufferingPolicy: .bufferingNewest(500))
    }

    /// Cuánto vive una grabación sin exportar.
    static let retention: TimeInterval = 7 * 86_400

    /// Empieza a grabar la sesión `sessionID` en Application Support/Labkia/Lab/<id>.m4a.
    func start(sessionID: UUID) throws {
        try Self.prepareDirectory()
        Self.purgeExpired()
        let url = Self.directory.appending(path: "\(sessionID.uuidString).m4a")
        let source = input
        writer = Task.detached {
            var file: AVAudioFile?
            for await item in source {
                let buffer = item.buffer
                if file == nil {
                    let settings: [String: Any] = [AVFormatIDKey: kAudioFormatMPEG4AAC,
                                                   AVSampleRateKey: buffer.format.sampleRate,
                                                   AVNumberOfChannelsKey: buffer.format.channelCount,
                                                   AVEncoderBitRateKey: 64_000]
                    file = try? AVAudioFile(forWriting: url, settings: settings,
                                            commonFormat: buffer.format.commonFormat, interleaved: buffer.format.isInterleaved)
                    if file != nil { Self.protect(url) }
                }
                try? file?.write(from: buffer)
            }
            return file == nil ? nil : url
        }
    }

    /// Recibe un búfer (copia) desde el hilo de audio: solo lo encola.
    func append(_ buffer: AVAudioPCMBuffer) {
        continuation.yield(LabBuffer(buffer: buffer))
    }

    /// Termina y devuelve el archivo para compartirlo a la Mac (hoja de compartir).
    func stop() async -> URL? {
        continuation.finish()
        guard let url = await writer?.value else { return nil }
        Self.protect(url)
        return url
    }

    // MARK: Blindaje

    /// Crea la carpeta cifrada y fuera de respaldos (y lo reafirma si ya existía).
    static func prepareDirectory() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                attributes: [.protectionKey: FileProtectionType.completeUnlessOpen])
        protect(directory)
    }

    /// Cifrado de iOS con el teléfono bloqueado y fuera de los respaldos.
    static func protect(_ url: URL) {
        try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUnlessOpen],
                                               ofItemAtPath: url.path(percentEncoded: false))
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var target = url
        try? target.setResourceValues(values)
    }

    /// Borra una grabación en cuanto se exportó a la Mac (llamar al cerrar la hoja de compartir con éxito).
    static func discard(_ url: URL) {
        guard url.deletingLastPathComponent().standardizedFileURL == directory.standardizedFileURL else { return }
        try? FileManager.default.removeItem(at: url)
    }

    /// Borra las grabaciones con más de `retention` sin exportar.
    static func purgeExpired(now: Date = Date()) {
        let fm = FileManager.default
        let files = (try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.creationDateKey])) ?? []
        for file in files {
            let created = (try? file.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
            if now.timeIntervalSince(created) > retention { try? fm.removeItem(at: file) }
        }
    }

    /// Borra todas las grabaciones del laboratorio.
    static func discardAll() {
        try? FileManager.default.removeItem(at: directory)
    }
}

/// Un búfer cuyo dueño es quien lo recibe (el productor entrega una copia y no la vuelve a tocar).
private struct LabBuffer: @unchecked Sendable { let buffer: AVAudioPCMBuffer }
#endif
