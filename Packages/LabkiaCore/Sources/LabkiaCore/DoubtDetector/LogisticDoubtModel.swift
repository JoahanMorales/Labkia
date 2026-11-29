import Foundation

/// Capa 3 (IDEA §5.3): probabilidad de traba con una regresión logística sobre `DoubtFeatures`.
/// Apagada por defecto: decide la capa 1 + 2 hasta que un `weights.json` validado les gane en la suite (LBK-036).
/// Un archivo inválido (nombres desconocidos, números no finitos, umbral fuera de (0, 1)) se rechaza: siguen las reglas.
public struct LogisticDoubtModel: Sendable, Equatable {
    public let weights: ModelWeights

    public init?(weights: ModelWeights) {
        let known = Set(DoubtFeatures.names + ["sesgo"])
        guard weights.threshold.isFinite, weights.threshold > 0, weights.threshold < 1,
              !weights.weights.isEmpty, weights.weights.allSatisfy({ known.contains($0.key) && $0.value.isFinite })
        else { return nil }
        self.weights = weights
    }

    /// Lee un `weights.json`; nil si falta o no es válido.
    public static func load(from url: URL) -> LogisticDoubtModel? {
        guard let data = try? Data(contentsOf: url),
              let weights = try? JSONDecoder().decode(ModelWeights.self, from: data) else { return nil }
        return LogisticDoubtModel(weights: weights)
    }

    /// Probabilidad de traba (0–1). Determinista: la misma entrada da siempre lo mismo.
    public func probability(_ features: [String: Double]) -> Double {
        var z = weights.weights["sesgo"] ?? 0
        for name in DoubtFeatures.names { z += (weights.weights[name] ?? 0) * (features[name] ?? 0) }
        return 1 / (1 + exp(-z))
    }

    /// Si la probabilidad llega al umbral del archivo.
    public func shouldCue(_ features: [String: Double]) -> Bool { probability(features) >= weights.threshold }
}
