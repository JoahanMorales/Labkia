import Foundation
import LabkiaCore

/// Convierte un plan de práctica (`PracticePlanner`, LBK-023) en un ensayo solo con esos tramos: cada oración con la
/// anterior de contexto, en el orden del guion. El ensayo recibe una versión recortada del guion (misma versión,
/// mismas `stableID`; los índices se renumeran desde 0), así el motor, las pistas precalculadas y el análisis por
/// `stableID` funcionan igual. El ensayo general usa el guion completo.
enum PracticeLaunch {
    static func request(for plan: PracticePlan, scriptID: UUID, version: ScriptVersion) -> RehearsalRequest? {
        let mode: SessionMode = switch plan.kind {
        case .loDificil: .loDificil
        case .calentamiento, .haciaLaFecha: .calentamiento
        case .ensayoGeneral: .ensayoGeneral
        }
        if plan.kind == .ensayoGeneral {
            return RehearsalRequest(scriptID: scriptID, version: version, mode: mode, planID: plan.id)
        }
        guard let subset = trimmed(version, to: plan.items) else { return nil }
        return RehearsalRequest(scriptID: scriptID, version: subset, mode: mode, planID: plan.id)
    }

    /// La versión con solo las oraciones del plan y su contexto, renumeradas en orden.
    static func trimmed(_ version: ScriptVersion, to items: [PracticeItem]) -> ScriptVersion? {
        let wanted = Set(items.flatMap { [$0.contextSegmentIndex, $0.segmentIndex].compactMap { $0 } })
        let kept = version.segments.filter { wanted.contains($0.index) }.sorted { $0.index < $1.index }
        guard !kept.isEmpty else { return nil }
        var subset = version
        subset.segments = kept.enumerated().map { offset, segment in
            var copy = segment
            copy.index = offset
            return copy
        }
        return subset
    }
}
