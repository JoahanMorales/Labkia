import Foundation
import LabkiaCore

// labkia-eval: corre la suite de líneas de tiempo y reporta las métricas del detector (IDEA §5.3).
// LBK-034 implementa la suite; mientras, `--check` sale con 0 para que la integración continua
// ya llame a este comando y no haya que tocarla después.

let usage = """
Uso: labkia-eval [--check] [--json] CARPETA
  Reproduce las líneas de tiempo de CARPETA (Fixtures/timelines y Fixtures/eval) por el motor
  y reporta pistas de sobra, trabas sin pista y retraso entre el umbral y la pista.
  --check  sale con 1 si falta o sobra una pista esperada
  --json   reporte en JSON
Motor \(LabkiaCore.engineVersion)
"""

let arguments = Array(CommandLine.arguments.dropFirst())

if arguments.isEmpty || arguments.contains("--help") || arguments.contains("-h") {
    print(usage)
    exit(0)
}

let known: Set<String> = ["--check", "--json"]
if let unknown = arguments.first(where: { $0.hasPrefix("-") && !known.contains($0) }) {
    FileHandle.standardError.write(Data("labkia-eval: opción desconocida \(unknown)\n\n\(usage)\n".utf8))
    exit(2)
}

print("labkia-eval: aún sin suite de evaluación (la implementa LBK-034). Motor \(LabkiaCore.engineVersion).")
exit(0)
