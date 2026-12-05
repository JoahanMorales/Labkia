import AVFoundation
import Foundation
import LabkiaCore

/// Voz de las pistas (IDEA §5.2, LBK-015). Implementa `CueSpeaking`:
/// - `prepare`: al guardar el guion genera un archivo por oración con `AVSpeechSynthesizer` (voz es-MX) y guarda en
///   qué segundo empieza cada palabra. Nunca sintetiza durante el ensayo. Solo regenera las oraciones que cambiaron.
/// - `play`: reproduce solo el tramo de palabras de la pista, desde audio precargado en memoria, con un desvanecido
///   corto; se cancela al instante. Suena como un susurro (LBK-061): volumen bajo (`setOutput`), fundido de entrada,
///   y en «Solo pantalla» no suena nada. Si falta el archivo no suena nada (el tono de IDEA §7 es opcional).
/// Comparte el `AVAudioEngine` de la sesión de audio (LBK-013) para no pelear por la ruta de audio.
actor SynthesizedCueSpeaker: CueSpeaking {
    private let engine: AVAudioEngine
    private let player = AVAudioPlayerNode()
    /// La carpeta base; los audios viven en una subcarpeta por voz, así cambiar de voz regenera todo.
    private let baseDirectory: URL
    private var directory: URL
    /// La voz grabada del usuario (LBK-066): tiene prioridad sobre cualquier voz sintetizada.
    private let recordedDirectory: URL
    private var voice: AVSpeechSynthesisVoice?
    private var voiceResolved = false
    /// De qué carpeta salió el audio de cada oración cuando no estaba en la de la voz actual (audio de otra voz:
    /// mejor eso que el tono hasta que `prepare` lo regenere).
    private var sourceFolder: [String: URL] = [:]
    private var audios: [String: SegmentAudio] = [:]
    private var buffers: [String: AVAudioPCMBuffer] = [:]
    private var attached = false
    /// Milisegundos entre la orden de reproducir y el inicio del sonido de la última pista (meta < 150 ms).
    private(set) var lastLatencyMilliseconds: Double?
    private var mode: CueOutputMode = .voice
    private var volume: Float = Float(CueOutput.defaultVolume)
    private let toneFallback: Bool
    /// Cuántas pistas llegaron a programarse en el reproductor (para las pruebas).
    private(set) var scheduledCount = 0
    var playerVolume: Float { player.volume }
    /// De qué carpeta salió el audio en memoria de esa oración (para las pruebas); nil si no hay audio cargado.
    func sourceDirectory(of stableID: String) -> URL? {
        buffers[stableID] == nil ? nil : (sourceFolder[stableID] ?? directory)
    }

    /// `directory`: la carpeta de audios de pistas en Caches (`LabkiaStorage.cueAudioDirectory`, LBK-016).
    /// `toneFallback`: si falta el audio de la oración, suena el tono de 880 Hz (apagado por defecto: molesta).
    /// `recorded`: la carpeta con la voz grabada del usuario (LBK-066); una oración grabada suena con su grabación.
    init(engine: AVAudioEngine,
         directory: URL = URL.cachesDirectory.appending(path: "Labkia/cues", directoryHint: .isDirectory),
         recorded: URL = RecordedVoiceStore.defaultDirectory,
         toneFallback: Bool = false) {
        self.engine = engine
        recordedDirectory = recorded
        baseDirectory = directory
        self.directory = directory
        self.toneFallback = toneFallback
    }

    /// Voz o solo pantalla, y el volumen de la pista (0–1, relativo al del sistema).
    func setOutput(_ mode: CueOutputMode, volume: Double) {
        self.mode = mode
        self.volume = Float(min(1, max(0, volume)))
        if mode == .screen { player.stop() }       // pasar a Solo pantalla calla la pista que estaba sonando
        if attached { player.volume = self.volume }
    }

    // MARK: CueSpeaking

    func prepare(_ requests: [CueAudioRequest]) async throws -> [SegmentAudio] {
        await selectVoice()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var result: [SegmentAudio] = []
        for request in requests {
            let fileName = "\(request.segmentStableID).caf"
            if sourceFolder.removeValue(forKey: request.segmentStableID) != nil {
                audios[request.segmentStableID] = nil
                buffers[request.segmentStableID] = nil
            }
            if let cached = audios[request.segmentStableID] ?? loadIndex(request.segmentStableID),
               FileManager.default.fileExists(atPath: directory.appending(path: fileName).path(percentEncoded: false)) {
                result.append(cached)       // la oración no cambió: no se regenera
                continue
            }
            let audio = try await synthesize(request, fileName: fileName)
            audios[request.segmentStableID] = audio
            saveIndex(audio)
            result.append(audio)
        }
        return result
    }

    func play(_ cue: Cue) async {
        let requested = ContinuousClock.now
        guard mode == .voice else { return }       // Solo pantalla: la pista se ve, no se oye
        attachIfNeeded()
        player.volume = volume
        let fallback = toneFallback ? Self.tone(format: player.outputFormat(forBus: 0)) : nil
        guard let buffer = slice(for: cue) ?? fallback else { return }
        player.stop()
        // El audio sintetizado es mono y el mezclador suele ser estéreo: el reproductor debe tener el formato del
        // búfer (si no, `scheduleBuffer` lanza una excepción y cierra la app); el mezclador convierte a la salida.
        if Self.needsReconnect(player: player.outputFormat(forBus: 0), buffer: buffer.format) {
            engine.disconnectNodeOutput(player)
            engine.connect(player, to: engine.mainMixerNode, format: buffer.format)
        }
        Self.schedule(buffer, on: player)
        scheduledCount += 1
        if !engine.isRunning { try? engine.start() }
        // Sin motor en marcha `play()` lanza una excepción de Objective-C y cierra la app.
        guard engine.isRunning else { return }
        player.play()
        let elapsed = ContinuousClock.now - requested
        lastLatencyMilliseconds = Double(elapsed.components.attoseconds) / 1e15 + Double(elapsed.components.seconds) * 1000
    }

    /// Si el reproductor no puede programar este búfer tal cual (canales o frecuencia distintos).
    static func needsReconnect(player: AVAudioFormat, buffer: AVAudioFormat) -> Bool {
        player.channelCount != buffer.channelCount || player.sampleRate != buffer.sampleRate
    }

    /// Programa el búfer sin esperar a que termine de sonar (la variante async esperaría la reproducción completa).
    private static func schedule(_ buffer: AVAudioPCMBuffer, on player: AVAudioPlayerNode) {
        player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
    }

    func cancel() async {
        player.stop()
    }

    /// Lo que dura el recorte de esa pista: el mismo tramo que `slice(for:)` (del inicio de su primera palabra al de la
    /// siguiente a la última, o al final del audio). nil si no hay audio de la oración: el motor estima.
    func duration(of cue: Cue) async -> Double? {
        if buffers[cue.segmentStableID] == nil { preload([cue.segmentStableID]) }
        guard let audio = audios[cue.segmentStableID] ?? loadIndex(cue.segmentStableID),
              let source = buffers[cue.segmentStableID], audio.wordStartTimes.indices.contains(cue.startWord),
              source.format.sampleRate > 0 else { return nil }
        let total = Double(source.frameLength) / source.format.sampleRate
        let endWord = cue.startWord + cue.wordCount
        let end = endWord < audio.wordStartTimes.count ? audio.wordStartTimes[endWord] : total
        let length = min(end, total) - audio.wordStartTimes[cue.startWord]
        return length > 0 ? length : nil
    }

    /// Deja en memoria el audio de estas oraciones (la actual y la siguiente) para no leer disco al dar la pista.
    func preload(_ stableIDs: [String]) {
        resolveVoiceIfNeeded()
        for id in stableIDs where buffers[id] == nil {
            // La primera carpeta que se pueda leer: con el teléfono bloqueado la voz grabada no se abre (protección
            // completa) y suena la sintetizada.
            for folder in folders(containing: id) {
                let url = folder.appending(path: "\(id).caf")
                guard let file = try? AVAudioFile(forReading: url),
                      let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
                      (try? file.read(into: buffer)) != nil else { continue }
                if folder != directory { sourceFolder[id] = folder } else { sourceFolder[id] = nil }
                audios[id] = nil
                buffers[id] = buffer
                break
            }
        }
        let keep = Set(stableIDs)
        if buffers.count > 4 { buffers = buffers.filter { keep.contains($0.key) } }
    }

    // MARK: Voz

    /// Al preparar: elige la voz (`CueVoice.current`, que pide permiso una vez para la Voz personal).
    private func selectVoice() async {
        use(await CueVoice.current())
    }

    /// Al ensayar sin `prepare` previo (el modelo del ensayo solo precarga): la voz con el permiso que ya hay.
    private func resolveVoiceIfNeeded() {
        if !voiceResolved { use(CueVoice.resolve()) }
    }

    /// Apunta a la carpeta de esa voz y, si cambió, olvida el audio en memoria.
    private func use(_ chosen: AVSpeechSynthesisVoice?) {
        voiceResolved = true
        voice = chosen
        let folder = baseDirectory.appending(path: CueVoice.folderName(for: chosen?.identifier), directoryHint: .isDirectory)
        guard folder != directory else { return }
        directory = folder
        audios = [:]
        buffers = [:]
        sourceFolder = [:]
    }

    /// Las carpetas con el audio de esa oración, en orden de preferencia: la voz grabada del usuario (LBK-066), la
    /// voz sintetizada actual y, si no está, la de otra voz o la carpeta base (audios de antes de LBK-055), para no
    /// caer en el tono.
    private func folders(containing stableID: String) -> [URL] {
        let fm = FileManager.default
        func has(_ folder: URL) -> Bool {
            fm.fileExists(atPath: folder.appending(path: "\(stableID).caf").path(percentEncoded: false))
                && fm.fileExists(atPath: folder.appending(path: "\(stableID).json").path(percentEncoded: false))
        }
        let others = (try? fm.contentsOfDirectory(at: baseDirectory, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
        let voices = others.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true && $0 != directory }
        var seen = Set<String>()
        return ([recordedDirectory, directory, baseDirectory] + voices)
            .filter { seen.insert($0.standardizedFileURL.path).inserted }
            .filter(has)
    }

    // MARK: Síntesis

    private func synthesize(_ request: CueAudioRequest, fileName: String) async throws -> SegmentAudio {
        let url = directory.appending(path: fileName)
        let utterance = AVSpeechUtterance(string: request.text)
        utterance.voice = voice ?? AVSpeechSynthesisVoice(language: "es-MX")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.95
        let tokenRanges = Self.tokenRanges(in: request.text, count: request.words.count)
        let collector = SynthesisCollector(url: url, tokenRanges: tokenRanges)
        let synthesizer = AVSpeechSynthesizer()
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            collector.onFinish = { error in
                if let error { continuation.resume(throwing: error) } else { continuation.resume() }
            }
            synthesizer.write(utterance, toBufferCallback: { buffer in
                collector.append(buffer)
            }, toMarkerCallback: { markers in
                collector.mark(markers)
            })
        }
        return SegmentAudio(segmentStableID: request.segmentStableID, fileName: fileName,
                            wordStartTimes: collector.wordStartTimes(count: request.words.count))
    }

    /// El rango de texto de cada palabra (tokens con letras o números, igual que `CueBuilder`).
    static func tokenRanges(in text: String, count: Int) -> [NSRange] {
        let ns = text as NSString
        var ranges: [NSRange] = []
        var location = 0
        for token in text.split(whereSeparator: \.isWhitespace) where token.contains(where: { $0.isLetter || $0.isNumber }) {
            let range = ns.range(of: String(token), range: NSRange(location: location, length: ns.length - location))
            guard range.location != NSNotFound else { break }
            ranges.append(range)
            location = range.location + range.length
        }
        return ranges.count == count ? ranges : []
    }

    // MARK: Reproducción

    private func attachIfNeeded() {
        guard !attached else { return }
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: nil)
        attached = true
    }

    /// Entrada suave de la pista (un susurro que aparece, no un anuncio) y salida corta sin chasquido.
    static let fadeInSeconds = 0.06
    static let fadeOutSeconds = 0.03

    /// Solo el tramo de la pista: de la palabra de inicio hasta la siguiente a la última, con fundido de entrada y salida.
    private func slice(for cue: Cue) -> AVAudioPCMBuffer? {
        if buffers[cue.segmentStableID] == nil { preload([cue.segmentStableID]) }
        guard let audio = audios[cue.segmentStableID] ?? loadIndex(cue.segmentStableID),
              let source = buffers[cue.segmentStableID], audio.wordStartTimes.indices.contains(cue.startWord) else { return nil }
        let rate = source.format.sampleRate
        let start = AVAudioFramePosition(audio.wordStartTimes[cue.startWord] * rate)
        let endWord = cue.startWord + cue.wordCount
        let end = endWord < audio.wordStartTimes.count
            ? AVAudioFramePosition(audio.wordStartTimes[endWord] * rate)
            : AVAudioFramePosition(source.frameLength)
        let length = AVAudioFrameCount(max(0, min(end, AVAudioFramePosition(source.frameLength)) - start))
        guard length > 0, let out = AVAudioPCMBuffer(pcmFormat: source.format, frameCapacity: length),
              let input = source.floatChannelData, let output = out.floatChannelData else { return nil }
        out.frameLength = length
        let fadeIn = min(Int(rate * Self.fadeInSeconds), Int(length) / 2)
        let fadeOut = min(Int(rate * Self.fadeOutSeconds), Int(length) / 2)
        for channel in 0..<Int(source.format.channelCount) {
            for i in 0..<Int(length) {
                var gain: Float = 1
                if i < fadeIn { gain = Float(i) / Float(max(1, fadeIn)) }
                if i >= Int(length) - fadeOut { gain = min(gain, Float(Int(length) - i) / Float(max(1, fadeOut))) }
                output[channel][i] = input[channel][Int(start) + i] * gain
            }
        }
        return out
    }

    /// Tono corto de 880 Hz (0.15 s): respaldo opcional (`toneFallback`) cuando no hay audio de la oración.
    static func tone(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let rate = format.sampleRate > 0 ? format.sampleRate : 44_100
        guard let mono = AVAudioFormat(standardFormatWithSampleRate: rate, channels: max(1, format.channelCount)),
              let buffer = AVAudioPCMBuffer(pcmFormat: mono, frameCapacity: AVAudioFrameCount(rate * 0.15)),
              let data = buffer.floatChannelData else { return nil }
        buffer.frameLength = buffer.frameCapacity
        for channel in 0..<Int(mono.channelCount) {
            for i in 0..<Int(buffer.frameLength) {
                let envelope = sin(Double.pi * Double(i) / Double(buffer.frameLength))
                data[channel][i] = Float(sin(2 * Double.pi * 880 * Double(i) / rate) * 0.25 * envelope)
            }
        }
        return buffer
    }

    // MARK: Índice (tiempos por palabra) junto al audio

    private func indexURL(_ stableID: String) -> URL {
        (sourceFolder[stableID] ?? directory).appending(path: "\(stableID).json")
    }

    private func saveIndex(_ audio: SegmentAudio) {
        try? JSONEncoder().encode(audio).write(to: indexURL(audio.segmentStableID), options: .atomic)
    }

    private func loadIndex(_ stableID: String) -> SegmentAudio? {
        guard let data = try? Data(contentsOf: indexURL(stableID)),
              let audio = try? JSONDecoder().decode(SegmentAudio.self, from: data) else { return nil }
        audios[stableID] = audio
        return audio
    }
}

/// Junta los búferes y marcadores que entrega `AVSpeechSynthesizer.write` desde su propio hilo.
/// `@unchecked Sendable`: todo el estado está protegido por `lock`.
private final class SynthesisCollector: @unchecked Sendable {
    private let lock = NSLock()
    private let url: URL
    private let tokenRanges: [NSRange]
    private var file: AVAudioFile?
    private var framesWritten: AVAudioFramePosition = 0
    private var sampleRate: Double = 0
    private var starts: [Int: Double] = [:]
    private var finished = false
    var onFinish: ((Error?) -> Void)?

    init(url: URL, tokenRanges: [NSRange]) {
        self.url = url
        self.tokenRanges = tokenRanges
    }

    func append(_ buffer: AVAudioBuffer) {
        lock.lock(); defer { lock.unlock() }
        guard !finished else { return }
        guard let pcm = buffer as? AVAudioPCMBuffer, pcm.frameLength > 0 else {
            finished = true
            file = nil      // cierra el archivo
            onFinish?(nil)
            return
        }
        do {
            if file == nil {
                try? FileManager.default.removeItem(at: url)
                file = try AVAudioFile(forWriting: url, settings: pcm.format.settings,
                                       commonFormat: pcm.format.commonFormat, interleaved: pcm.format.isInterleaved)
                sampleRate = pcm.format.sampleRate
            }
            try file?.write(from: pcm)
            framesWritten += AVAudioFramePosition(pcm.frameLength)
        } catch {
            finished = true
            onFinish?(error)
        }
    }

    /// Cada marcador de palabra llega en orden con el audio: su inicio es lo ya escrito en ese momento.
    func mark(_ markers: [AVSpeechSynthesisMarker]) {
        lock.lock(); defer { lock.unlock() }
        let seconds = sampleRate > 0 ? Double(framesWritten) / sampleRate : 0
        for marker in markers where marker.mark == .word {
            guard let index = tokenRanges.firstIndex(where: { NSLocationInRange(marker.textRange.location, $0) }),
                  starts[index] == nil else { continue }
            starts[index] = seconds
        }
    }

    /// Un tiempo por palabra; las que no tuvieron marcador se interpolan entre sus vecinas.
    func wordStartTimes(count: Int) -> [Double] {
        lock.lock(); defer { lock.unlock() }
        let total = sampleRate > 0 ? Double(framesWritten) / sampleRate : 0
        var times = (0..<count).map { starts[$0] }
        var last = 0.0
        for i in 0..<count {
            if let t = times[i] { last = t; continue }
            let next = (i + 1..<count).first { times[$0] != nil }.flatMap { times[$0] } ?? total
            let gap = (next - last) / Double((i + 1..<count).first { times[$0] != nil }.map { $0 - i + 1 } ?? (count - i + 1))
            times[i] = last + gap
            last = times[i]!
        }
        return times.map { $0 ?? 0 }
    }
}
