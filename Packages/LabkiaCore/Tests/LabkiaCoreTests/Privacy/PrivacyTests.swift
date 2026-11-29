import Foundation
import Testing
@testable import LabkiaCore

/// C5 (IDEA §8): el núcleo es Foundation puro y ningún dato guardado contiene audio.
@Suite struct PrivacyTests {
    static let sources: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()   // Privacy
        .deletingLastPathComponent()   // LabkiaCoreTests
        .deletingLastPathComponent()   // Tests
        .deletingLastPathComponent()   // LabkiaCore
        .appendingPathComponent("Sources/LabkiaCore")

    static func swiftFiles() throws -> [URL] {
        let enumerator = try #require(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        return enumerator.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
    }

    @Test func el_nucleo_solo_importa_foundation() throws {
        let files = try Self.swiftFiles()
        #expect(files.count > 10)
        var offenders: [String] = []
        for file in files {
            for line in try String(contentsOf: file, encoding: .utf8).split(separator: "\n") {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                guard trimmed.hasPrefix("import ") || trimmed.contains(" import ") && trimmed.hasPrefix("@") else { continue }
                let module = trimmed.split(separator: " ").last.map(String.init) ?? ""
                if module != "Foundation" { offenders.append("\(file.lastPathComponent): \(trimmed)") }
            }
        }
        #expect(offenders.isEmpty, "imports que no son Foundation: \(offenders)")
    }

    @Test func ningun_modelo_guarda_audio() throws {
        // Ningún registro guardado tiene campos de audio crudo (muestras, búferes, archivos de grabación).
        let forbidden = ["samples", "pcm", "audioData", "buffer", "recording", "waveform"]
        let records: [any Encodable] = [
            StreamChunk(id: UUID(), sessionID: UUID(), sequence: 0, frames: [AudioFrame(t: 0, rms: 0.1, peak: 0.2)],
                        words: [RecognizedWord(text: "hola", isFinal: true, spokenAt: 0, receivedAt: 0.5)]),
            CueEvent(id: UUID(), sessionID: UUID(), t: 1, segmentStableID: "s", segmentIndex: 0, wordIndex: 0,
                     trigger: .silencio, silenceBefore: 1, maxLevel: .corta),
            SessionBuilder.session(startedAt: Date()),
        ]
        for record in records {
            let json = String(decoding: try JSONEncoder().encode(AnyEncodable(record)), as: UTF8.self).lowercased()
            for word in forbidden { #expect(!json.contains("\"\(word.lowercased())\""), "campo de audio \(word) en \(json)") }
        }
        // Un nivel de audio es un número por bloque de 20 ms: no se puede escuchar.
        let frameKeys = try JSONSerialization.jsonObject(with: JSONEncoder().encode(AudioFrame(t: 0, rms: 0.1, peak: 0.2)))
        #expect(Set(((frameKeys as? [String: Any]) ?? [:]).keys) == ["t", "rms", "peak"])
    }
}

private struct AnyEncodable: Encodable {
    let value: any Encodable
    init(_ value: any Encodable) { self.value = value }
    func encode(to encoder: Encoder) throws { try value.encode(to: encoder) }
}
