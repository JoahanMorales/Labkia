import Foundation
import LabkiaCore

// labkia-eval: corre la suite de líneas de tiempo y reporta las métricas del detector (IDEA §5.3, LBK-034).

let usage = """
Uso: labkia-eval [--check] [--json] [CARPETA]
  Reproduce por el motor las líneas de tiempo de CARPETA/timelines y CARPETA/eval (por defecto: Fixtures)
  y reporta pistas de sobra, trabas sin pista y retraso respecto al silencio esperado.
  --check  sale con 1 si en alguna línea sobra o falta una pista esperada
  --json   reporte en JSON (para comparar dos versiones de DetectorConfig)
Motor \(LabkiaCore.engineVersion)
"""

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.contains("--help") || arguments.contains("-h") {
    print(usage)
    exit(0)
}
let known: Set<String> = ["--check", "--json"]
if let unknown = arguments.first(where: { $0.hasPrefix("-") && !known.contains($0) }) {
    FileHandle.standardError.write(Data("labkia-eval: opción desconocida \(unknown)\n\n\(usage)\n".utf8))
    exit(2)
}
let folder = arguments.first { !$0.hasPrefix("-") } ?? "Fixtures"
let fixtures = URL(fileURLWithPath: folder, isDirectory: true).standardizedFileURL

// await de nivel superior: el código de main.swift corre en el actor principal, así que esperar con un semáforo
// a una tarea que hereda ese actor sería un bloqueo mutuo.
do {
    let report = try await SuiteRunner.run(fixtures: fixtures)
    print(arguments.contains("--json") ? try SuiteRunner.json(report) : SuiteRunner.table(report))
    if report.entries.isEmpty {
        FileHandle.standardError.write(Data("labkia-eval: no hay líneas de tiempo en \(fixtures.path)\n".utf8))
        exit(arguments.contains("--check") ? 1 : 0)
    }
    exit(arguments.contains("--check") && !report.passed ? 1 : 0)
} catch {
    FileHandle.standardError.write(Data("labkia-eval: \(error)\n".utf8))
    exit(2)
}
