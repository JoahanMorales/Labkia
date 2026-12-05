import AVFoundation
import Foundation
import LabkiaCore
import Testing
@testable import Labkia

/// Tu propia voz en las pistas (LBK-066): una oración grabada suena con la grabación, editarla la descarta y
/// «Borrar mi voz» no deja nada.
@Suite(.serialized) struct RecordedVoiceTests {
    private static func folder(_ name: String) -> URL {
        URL.temporaryDirectory.appending(path: "lbk066-\(name)-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    /// Un audio corto (1 s, un tono) como si fuera una oración leída.
    private static func audio(at url: URL, seconds: Double = 1) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 22_050, channels: 1))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(22_050 * seconds)))
        buffer.frameLength = buffer.frameCapacity
        let data = try #require(buffer.floatChannelData)
        for i in 0..<Int(buffer.frameLength) { data[0][i] = Float(sin(Double(i) * 0.1) * 0.3) }
        let file = try AVAudioFile(forWriting: url, settings: format.settings, commonFormat: format.commonFormat,
                                   interleaved: format.isInterleaved)
        try file.write(from: buffer)
    }

    @Test func una_oracion_grabada_suena_con_la_grabacion_y_no_con_la_voz_sintetica() async throws {
        let synthetic = Self.folder("sintetica"), recorded = Self.folder("mi-voz"), temp = Self.folder("tmp")
        // La voz sintética de esa oración ya existe…
        try Self.audio(at: synthetic.appending(path: "s1.caf"))
        try JSONEncoder().encode(SegmentAudio(segmentStableID: "s1", fileName: "s1.caf", wordStartTimes: [0, 0.5]))
            .write(to: synthetic.appending(path: "s1.json"))
        // …y el usuario la grabó con su voz.
        let store = RecordedVoiceStore(directory: recorded)
        try Self.audio(at: temp.appending(path: "toma.caf"))
        try store.save(stableID: "s1", audio: temp.appending(path: "toma.caf"), wordStartTimes: [0.1, 0.6])
        #expect(store.has("s1"))

        let speaker = SynthesizedCueSpeaker(engine: AVAudioEngine(), directory: synthetic, recorded: recorded)
        await speaker.preload(["s1"])
        let source = await speaker.sourceDirectory(of: "s1")
        #expect(source?.standardizedFileURL.path == recorded.standardizedFileURL.path)

        await speaker.play(Cue(segmentStableID: "s1", segmentIndex: 0, startWord: 0, wordCount: 2, level: .corta,
                               text: "Buenas tardes"))
        #expect(await speaker.scheduledCount == 1)
        await speaker.cancel()
    }

    @Test func sin_grabacion_suena_la_voz_sintetica() async throws {
        let synthetic = Self.folder("sintetica"), recorded = Self.folder("mi-voz")
        try Self.audio(at: synthetic.appending(path: "s1.caf"))
        try JSONEncoder().encode(SegmentAudio(segmentStableID: "s1", fileName: "s1.caf", wordStartTimes: [0, 0.5]))
            .write(to: synthetic.appending(path: "s1.json"))
        let speaker = SynthesizedCueSpeaker(engine: AVAudioEngine(), directory: synthetic, recorded: recorded)
        await speaker.preload(["s1"])
        let source = await speaker.sourceDirectory(of: "s1")
        #expect(source?.standardizedFileURL.path == synthetic.standardizedFileURL.path)
    }

    @Test func editar_una_oracion_descarta_su_grabacion() throws {
        let store = RecordedVoiceStore(directory: Self.folder("mi-voz")), temp = Self.folder("tmp")
        let before = ScriptSegmenter.segment("Buenas tardes a todos. Hoy les presento Labkia.")
        for segment in before {
            let take = temp.appending(path: "\(segment.stableID).caf")
            try Self.audio(at: take)
            try store.save(stableID: segment.stableID, audio: take, wordStartTimes: segment.words.indices.map { Double($0) * 0.2 })
        }
        #expect(store.recordedIDs() == Set(before.map(\.stableID)))

        // Se edita la segunda oración: su id cambia y su grabación ya no corresponde a ningún texto.
        let after = ScriptSegmenter.segment("Buenas tardes a todos. Hoy les presento nuestro apuntador.")
        store.prune(keeping: Set(after.map(\.stableID)))
        #expect(store.has(before[0].stableID))
        #expect(!store.has(before[1].stableID))
        #expect(store.recordedIDs() == [before[0].stableID])
    }

    @Test func borrar_mi_voz_no_deja_archivos() throws {
        let directory = Self.folder("mi-voz"), temp = Self.folder("tmp")
        let store = RecordedVoiceStore(directory: directory)
        for id in ["a", "b"] {
            try Self.audio(at: temp.appending(path: "\(id).caf"))
            try store.save(stableID: id, audio: temp.appending(path: "\(id).caf"), wordStartTimes: [0])
        }
        let saved = try FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false))
        #expect(saved.count == 4)       // un audio y un índice por oración

        store.deleteAll()
        let left = (try? FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false))) ?? []
        #expect(left.isEmpty)
        #expect(store.recordedIDs().isEmpty)
    }

    @Test func la_grabacion_queda_fuera_de_los_respaldos() throws {
        let directory = Self.folder("mi-voz"), temp = Self.folder("tmp")
        let store = RecordedVoiceStore(directory: directory)
        try Self.audio(at: temp.appending(path: "a.caf"))
        try store.save(stableID: "a", audio: temp.appending(path: "a.caf"), wordStartTimes: [0])
        let values = try directory.resourceValues(forKeys: [.isExcludedFromBackupKey])
        #expect(values.isExcludedFromBackup == true)
    }

    @Test func los_tiempos_salen_de_las_palabras_reconocidas_y_se_interpolan_las_que_faltan() throws {
        let words = ["hoy", "les", "presento", "labkia"]
        // El reconocedor oyó tres de cuatro (no reconoció «les»).
        let heard = [VoiceTimings.Heard(text: "Hoy", start: 0.30), .init(text: "presento", start: 0.90),
                     .init(text: "Labkia", start: 1.50)]
        let times = try #require(VoiceTimings.align(heard, to: words, duration: 2.2))
        #expect(times.count == 4)
        #expect(abs(times[0] - 0.30) < 0.001)
        #expect(times[1] > 0.30 && times[1] < 0.90)
        #expect(abs(times[2] - 0.90) < 0.001)
        #expect(abs(times[3] - 1.50) < 0.001)
        // Si se entendió menos de la mitad, la toma no sirve: se pide repetir.
        #expect(VoiceTimings.align([.init(text: "hoy", start: 0.3)], to: words, duration: 2.2) == nil)
    }
}
