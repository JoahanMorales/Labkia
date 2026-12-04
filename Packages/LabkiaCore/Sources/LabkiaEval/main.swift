import Foundation
import LabkiaCore

// labkia-eval: corre la suite de líneas de tiempo y reporta las métricas del detector (IDEA §5.3, LBK-034).

let usage = """
Uso: labkia-eval [--check] [--json] [--config v0|v1|v2] [CARPETA]
  Reproduce por el motor las líneas de tiempo de CARPETA/timelines y CARPETA/eval (por defecto: Fixtures)
  y reporta pistas de sobra, trabas sin pista y retraso respecto al silencio esperado.
  --check  sale con 1 si en alguna línea sobra o falta una pista esperada
  --json   reporte en JSON (para comparar dos versiones de DetectorConfig)
  --config la versión de DetectorConfig con que corre el motor (por defecto: v0)
Motor \(LabkiaCore.engineVersion)
"""

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.contains("--help") || arguments.contains("-h") {
    print(usage)
    exit(0)
}
let configs: [String: DetectorConfig] = ["v0": .v0, "v1": .v1, "v2": .v2]
var config = DetectorConfig.v0
var positional: [String] = []
var flags: [String] = []
var rest = arguments[...]
while let argument = rest.popFirst() {
    if argument == "--config" {
        guard let name = rest.popFirst(), let chosen = configs[name] else {
            FileHandle.standardError.write(Data("labkia-eval: --config espera v0, v1 o v2\n\n\(usage)\n".utf8))
            exit(2)
        }
        config = chosen
    } else if argument.hasPrefix("-") {
        flags.append(argument)
    } else {
        positional.append(argument)
    }
}
let known: Set<String> = ["--check", "--json"]
if let unknown = flags.first(where: { !known.contains($0) }) {
    FileHandle.standardError.write(Data("labkia-eval: opción desconocida \(unknown)\n\n\(usage)\n".utf8))
    exit(2)
}
let folder = positional.first ?? "Fixtures"
let fixtures = URL(fileURLWithPath: folder, isDirectory: true).standardizedFileURL

// await de nivel superior: el código de main.swift corre en el actor principal, así que esperar con un semáforo
// a una tarea que hereda ese actor sería un bloqueo mutuo.
do {
    let report = try await SuiteRunner.run(fixtures: fixtures, config: config)
    print(flags.contains("--json") ? try SuiteRunner.json(report) : SuiteRunner.table(report))
    if report.entries.isEmpty {
        FileHandle.standardError.write(Data("labkia-eval: no hay líneas de tiempo en \(fixtures.path)\n".utf8))
        exit(flags.contains("--check") ? 1 : 0)
    }
    exit(flags.contains("--check") && !report.passed ? 1 : 0)
} catch {
    FileHandle.standardError.write(Data("labkia-eval: \(error)\n".utf8))
    exit(2)
}
