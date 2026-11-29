import Foundation
import Testing
@testable import LabkiaCore

@Suite struct PauseDetectorTests {
    /// Bloques de 20 ms desde `from` durante `seconds`, con un nivel que puede variar por bloque.
    static func frames(from: Double, seconds: Double, rms: @Sendable (Int) -> Double) -> [AudioFrame] {
        let count = Int((seconds / 0.02).rounded())
        return (0..<count).map { k in AudioFrame(t: ((from + Double(k) * 0.02) * 100).rounded() / 100, rms: rms(k)) }
    }

    static func noise(_ level: Double) -> @Sendable (Int) -> Double { { k in level + (k % 2 == 0 ? 0.0005 : -0.0005) } }
    /// Voz: sílabas que suben y bajan (la voz fluctúa; el ruido no).
    static let voice: @Sendable (Int) -> Double = { k in [0.09, 0.15, 0.21, 0.12, 0.06][k % 5] }

    @Test func calibra_ruido_en_los_primeros_segundos() {
        var detector = PauseDetector()
        let calibration = Self.frames(from: 0, seconds: 2, rms: Self.noise(0.010))
        for frame in calibration.dropLast() {
            let state = detector.process(frame)
            #expect(!state.isCalibrated)
            #expect(!state.isSilent)
        }
        let state = detector.process(calibration.last!)
        #expect(state.isCalibrated)
        #expect(abs((state.noiseFloor ?? 0) - 0.010) < 0.001)
    }

    @Test func no_marca_silencio_con_voz_baja() {
        var detector = PauseDetector()
        for frame in Self.frames(from: 0, seconds: 2, rms: Self.noise(0.010)) { detector.process(frame) }
        // Voz baja, apenas por encima de 2.5 × ruido: sigue siendo voz.
        let soft: @Sendable (Int) -> Double = { k in [0.030, 0.045, 0.035, 0.050][k % 4] }
        for frame in Self.frames(from: 2, seconds: 3, rms: soft) {
            #expect(!detector.process(frame).isSilent)
        }
        // Por debajo del umbral sí es silencio.
        #expect(detector.process(AudioFrame(t: 5, rms: 0.012)).isSilent)
    }

    @Test func reporta_duracion_del_silencio() throws {
        var detector = PauseDetector()
        for frame in Self.frames(from: 0, seconds: 2, rms: Self.noise(0.010)) { detector.process(frame) }
        for frame in Self.frames(from: 2, seconds: 1, rms: Self.voice) { detector.process(frame) }
        var last = PauseState()
        for frame in Self.frames(from: 3, seconds: 1.2, rms: Self.noise(0.010)) { last = detector.process(frame) }
        #expect(last.isSilent)
        #expect(last.silenceStart == 3.0)
        #expect(abs(last.silenceDuration - 1.2) < 1e-9)
        let resumed = detector.process(AudioFrame(t: 4.2, rms: 0.15))
        #expect(!resumed.isSilent)
        #expect(resumed.silenceDuration == 0)
        #expect(resumed.completedPauses == 1)
        #expect(abs((resumed.medianPause ?? 0) - 1.2) < 1e-9)

        // Con la línea de tiempo del pitch: los tres silencios marcados miden lo que dice la fixture y la
        // mediana antes de la traba de la oración 7 es la de `marks` (0.40 s con 11 pausas).
        let timeline = try FixtureLoader.pitchTimeline()
        var pitch = PauseDetector()
        let marks = try #require(timeline.marks)
        var measured: [Double: Double] = [:]
        var medianAtStall: Double?
        var pausesAtStall = 0
        for event in timeline.events {
            guard case .level(let frame) = event else { continue }
            let state = pitch.process(frame)
            for mark in marks where abs(frame.t - (mark.start + mark.duration - 0.02)) < 0.001 {
                measured[mark.start] = state.silenceDuration
            }
            if let stall = marks.first(where: { $0.kind == "traba_media_oracion" }), abs(frame.t - stall.start) < 0.001 {
                medianAtStall = state.medianPause
                pausesAtStall = state.completedPauses
            }
        }
        for mark in marks {
            #expect(abs((measured[mark.start] ?? 0) - mark.duration) < 1e-6)
        }
        #expect(abs((medianAtStall ?? 0) - 0.40) < 1e-6)
        #expect(pausesAtStall == 11)
    }

    @Test func se_adapta_si_sube_el_ruido_de_fondo() {
        var detector = PauseDetector()
        for frame in Self.frames(from: 0, seconds: 2, rms: Self.noise(0.010)) { detector.process(frame) }
        for frame in Self.frames(from: 2, seconds: 2, rms: Self.voice) { detector.process(frame) }
        // La calle: el ruido sube a 0.030 y se queda ahí. Al principio parece voz; tras unos segundos
        // estable, se toma como el nuevo ruido y vuelve a haber silencio.
        var street = PauseState()
        for frame in Self.frames(from: 4, seconds: 4, rms: Self.noise(0.030)) { street = detector.process(frame) }
        #expect(street.isSilent)
        #expect(abs((street.noiseFloor ?? 0) - 0.030) < 0.002)
        // La voz en la calle sigue siendo voz, y el ruido de antes ya no basta para ser silencio.
        #expect(!detector.process(AudioFrame(t: 8, rms: 0.15)).isSilent)
        #expect(!detector.process(AudioFrame(t: 8.02, rms: 0.09)).isSilent)
    }
}
