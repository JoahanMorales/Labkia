import Foundation
import Testing
@testable import LabkiaCore

/// Riesgos de C2 (pistas de sobra) que encontró la revisión de LBK-006: el ruido no debe subir con la voz.
@Suite struct PauseDetectorRobustnessTests {
    static func run(_ detector: inout PauseDetector, from: Double, seconds: Double,
                    rms: @Sendable (Int) -> Double) -> PauseState {
        var state = detector.state
        for k in 0..<Int((seconds / 0.02).rounded()) {
            state = detector.process(AudioFrame(t: ((from + Double(k) * 0.02) * 100).rounded() / 100, rms: rms(k)))
        }
        return state
    }

    static func calibrated() -> PauseDetector {
        var detector = PauseDetector()
        _ = run(&detector, from: 0, seconds: 2) { k in 0.010 + (k % 2 == 0 ? 0.0005 : -0.0005) }
        return detector
    }

    @Test func la_voz_suave_que_fluctua_no_sube_el_ruido() {
        var detector = Self.calibrated()
        // Voz suave que a ratos cae cerca del ruido: no debe arrastrar el nivel de ruido hacia arriba.
        let soft: [Double] = [0.012, 0.020, 0.035, 0.050, 0.030, 0.045, 0.018, 0.040]
        let state = Self.run(&detector, from: 2, seconds: 8) { k in soft[k % soft.count] }
        #expect((state.noiseFloor ?? 1) <= 0.0125)
        #expect(!detector.process(AudioFrame(t: 10, rms: 0.035)).isSilent)
    }

    @Test func una_vocal_sostenida_de_menos_de_tres_segundos_no_es_ruido() {
        var detector = Self.calibrated()
        let held = Self.run(&detector, from: 2, seconds: 2.5) { _ in 0.040 }
        #expect(!held.isSilent)
        #expect(abs((held.noiseFloor ?? 0) - 0.010) < 0.001)
    }

    @Test func la_calibracion_aguanta_voz_en_mas_de_la_mitad_de_la_ventana() {
        var detector = PauseDetector()
        // El usuario empieza a hablar antes de que termine la calibración: 60 % de los bloques son voz.
        let state = Self.run(&detector, from: 0, seconds: 2) { k in k % 5 < 3 ? 0.15 : 0.010 }
        #expect(state.isCalibrated)
        #expect(abs((state.noiseFloor ?? 0) - 0.010) < 0.002)
    }
}
