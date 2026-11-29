import Testing
@testable import LabkiaCore

@Suite struct PackageTests {
    @Test func el_paquete_expone_la_version_del_motor() {
        #expect(!LabkiaCore.engineVersion.isEmpty)
    }
}
