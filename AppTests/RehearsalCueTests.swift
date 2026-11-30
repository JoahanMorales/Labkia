import AVFoundation
import Foundation
import LabkiaCore
import Testing
@testable import Labkia

/// La pista como susurro (LBK-061): «Solo pantalla» no suena y el volumen elegido llega al reproductor.
/// Sin audio preparado: el tono de respaldo (activado a propósito) es el audio que sonaría.
@Suite(.serialized) struct RehearsalCueTests {
    private static func speaker() -> SynthesizedCueSpeaker {
        let directory = URL.temporaryDirectory.appending(path: "lbk061-\(UUID().uuidString)", directoryHint: .isDirectory)
        return SynthesizedCueSpeaker(engine: AVAudioEngine(), directory: directory, toneFallback: true)
    }

    private static let cue = Cue(segmentStableID: "s1", segmentIndex: 0, startWord: 0, wordCount: 2, level: .corta,
                                 text: "Buenas tardes")

    @Test func la_preferencia_solo_pantalla_no_reproduce_audio() async {
        let speaker = Self.speaker()
        await speaker.setOutput(.screen, volume: 0.4)
        await speaker.play(Self.cue)
        #expect(await speaker.scheduledCount == 0)

        await speaker.setOutput(.voice, volume: 0.4)
        await speaker.play(Self.cue)
        #expect(await speaker.scheduledCount == 1)
        await speaker.cancel()
    }

    @Test func el_volumen_de_la_pista_se_aplica_al_reproducir() async {
        let speaker = Self.speaker()
        await speaker.setOutput(.voice, volume: 0.25)
        await speaker.play(Self.cue)
        #expect(abs(await speaker.playerVolume - 0.25) < 0.001)
        await speaker.cancel()
    }

    @Test func por_defecto_la_pista_va_baja_y_sin_tono() async {
        let directory = URL.temporaryDirectory.appending(path: "lbk061-\(UUID().uuidString)", directoryHint: .isDirectory)
        let speaker = SynthesizedCueSpeaker(engine: AVAudioEngine(), directory: directory)
        await speaker.play(Self.cue)
        #expect(await speaker.scheduledCount == 0)
        #expect(CueOutput.defaultVolume < 0.5)
    }

    @Test func avisa_si_no_hay_voz_en_espanol_mejorada() {
        let basic = CueVoice.Candidate(identifier: "b", language: "es-MX", isPersonal: false, quality: 1)
        let enhanced = CueVoice.Candidate(identifier: "e", language: "es-ES", isPersonal: false, quality: 2)
        let personal = CueVoice.Candidate(identifier: "p", language: "es-MX", isPersonal: true, quality: 1)
        let english = CueVoice.Candidate(identifier: "en", language: "en-US", isPersonal: false, quality: 3)
        #expect(CueVoice.needsBetterVoice([basic, english], personalAllowed: false))
        #expect(!CueVoice.needsBetterVoice([basic, enhanced], personalAllowed: false))
        #expect(!CueVoice.needsBetterVoice([basic, personal], personalAllowed: true))
        #expect(CueVoice.needsBetterVoice([basic, personal], personalAllowed: false))
    }
}
