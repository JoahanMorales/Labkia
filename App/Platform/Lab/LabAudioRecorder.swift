#if LABKIA_LAB
// Modo laboratorio (LBK-040, docs/data/DATA.md §2): SOLO en builds de desarrollo (condición LABKIA_LAB en Debug).
// Graba en AAC el audio de los ensayos de Joahan y Cristopher, junto al diario de la sesión, para regenerar líneas de
// tiempo si cambian el tamaño de bloque, el reconocedor o las señales del modelo, y para etiquetar con precisión.
// La pantalla muestra un aviso rojo visible mientras graba ("Grabando audio · laboratorio") y se activa por sesión.
// Nunca existe en Release ni en TestFlight: scripts/check-privacy.sh exige este #if en todo App/Platform/Lab/.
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

    /// Empieza a grabar la sesión `sessionID` en Application Support/Labkia/Lab/<id>.m4a.
    func start(sessionID: UUID) throws {
        try FileManager.default.createDirectory(at: Self.directory, withIntermediateDirectories: true)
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
        return await writer?.value
    }
}

/// Un búfer cuyo dueño es quien lo recibe (el productor entrega una copia y no la vuelve a tocar).
private struct LabBuffer: @unchecked Sendable { let buffer: AVAudioPCMBuffer }
#endif
