import Foundation
import LabkiaCore
import Observation

/// Lo que se ve al terminar un ensayo (LBK-067, IDEA §4 paso 5): el resumen de esa sesión y, si hubo oraciones donde
/// te trabas, el ensayo de solo esos tramos («Ensayar lo difícil»).
@MainActor @Observable
final class AfterRehearsalModel {
    let summary: SessionSummaryModel
    /// El ensayo de lo difícil (cada oración con traba y la anterior de contexto); nil si no hay nada difícil.
    private(set) var hardRequest: RehearsalRequest?
    /// Cuántas oraciones entran en «lo difícil».
    private(set) var hardCount = 0
    private(set) var loaded = false

    private let store: any EventStore
    private let scriptID: UUID

    init(store: any EventStore, scriptID: UUID, sessionID: UUID?) {
        self.store = store
        self.scriptID = scriptID
        summary = SessionSummaryModel(store: store, scriptID: scriptID, sessionID: sessionID)
    }

    func load() async {
        loaded = true
    }
}
