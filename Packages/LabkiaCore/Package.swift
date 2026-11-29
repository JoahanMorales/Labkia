// swift-tools-version: 6.0
// LabkiaCore: toda la lógica de Labkia, solo Foundation (IDEA §5.1). Compila en macOS, iOS y Linux.
// Todos los objetivos se declaran desde el día 1 para que ninguna tarea tenga que editar este archivo
// (docs/infra/INFRA.md §2.7).
import PackageDescription

let package = Package(
    name: "LabkiaCore",
    platforms: [
        .iOS("26.0"),
        .macOS(.v14),
    ],
    products: [
        .library(name: "LabkiaCore", targets: ["LabkiaCore"]),
        .executable(name: "labkia-eval", targets: ["LabkiaEval"]),
    ],
    targets: [
        .target(name: "LabkiaCore"),
        .executableTarget(
            name: "LabkiaEval",
            dependencies: ["LabkiaCore"]
        ),
        .testTarget(
            name: "LabkiaCoreTests",
            dependencies: ["LabkiaCore"]
        ),
    ]
)
