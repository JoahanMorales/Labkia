import Foundation

// Los protocolos del contrato (IDEA §6). Cada uno tiene su adaptador real en `App/Platform/` y su Fake en
// `Tests/LabkiaCoreTests/Support/`. El reloj (`LabkiaClock`) está en `Clock.swift`.

/// Niveles de audio del micrófono (adaptador: LBK-013).
public protocol AudioInput: Sendable {
    /// Empieza a escuchar; cada bloque de 20 ms llega como un `AudioFrame`.
    func start() async throws -> AsyncStream<AudioFrame>
    func stop() async
}

/// Voz a texto en el dispositivo (adaptador: LBK-014).
public protocol SpeechRecognizing: Sendable {
    /// Si el reconocimiento está disponible (idioma, recursos, permisos). Si no, el ensayo sigue solo con silencio.
    func isAvailable() async -> Bool
    func start() async throws -> AsyncStream<RecognizedWord>
    func stop() async
}

/// Voz de las pistas, pregenerada al guardar el guion (adaptador: LBK-015).
public protocol CueSpeaking: Sendable {
    /// Genera el audio de cada oración y devuelve los tiempos de cada palabra. Nunca se llama durante el ensayo.
    func prepare(_ requests: [CueAudioRequest]) async throws -> [SegmentAudio]
    func play(_ cue: Cue) async
    func cancel() async
    /// Lo que dura de verdad el audio de esa pista, en segundos; nil si no se sabe (el motor la estima).
    func duration(of cue: Cue) async -> Double?
}

extension CueSpeaking {
    /// Por defecto no se sabe: el motor estima 0.4 s por palabra (así los Fakes y adaptadores viejos no cambian).
    public func duration(of cue: Cue) async -> Double? { nil }
}

/// Dónde se guarda todo (adaptador: LBK-016). Solo agrega hechos; los únicos registros que se actualizan son
/// `Script` (título, fecha, versión actual) y `Session` (estado y cierre). Ver `docs/data/DATA.md`.
public protocol EventStore: Sendable {
    /// Agrega un hecho inmutable. Agregar un id que ya existe no hace nada (así mezclar respaldos no duplica).
    func append(_ record: Record) async throws
    func upsert(_ script: Script) async throws
    func upsert(_ session: Session) async throws

    func scripts() async throws -> [Script]
    func versions(scriptID: UUID) async throws -> [ScriptVersion]
    func sessions(scriptID: UUID?) async throws -> [Session]
    func records(sessionID: UUID) async throws -> [Record]

    /// Borra de verdad todos los datos del usuario (derecho de privacidad).
    func deleteAll() async throws
}
