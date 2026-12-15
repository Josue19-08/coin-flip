import Testing

@testable import AppSecurity

struct DeviceIntegrityTests {
    private func integrity(
        existing: Set<String> = [],
        canWrite: Bool = false,
        debugged: Bool = false
    ) -> DeviceIntegrity {
        DeviceIntegrity(
            fileExists: { existing.contains($0) },
            canWriteOutsideSandbox: { canWrite },
            isBeingDebugged: { debugged }
        )
    }

    @Test func aStockDevice_findsNothing() {
        #expect(integrity().findings().isEmpty)
    }

    @Test(arguments: DeviceIntegrity.jailbreakPaths)
    func anyJailbreakFile_meansJailbreak(path: String) {
        #expect(integrity(existing: [path]).findings() == [.jailbreak])
    }

    @Test func writingOutsideTheSandbox_meansJailbreak() {
        #expect(integrity(canWrite: true).findings() == [.jailbreak])
    }

    @Test func anAttachedDebugger_isReported() {
        #expect(integrity(debugged: true).findings() == [.debugger])
    }

    @Test func bothFindings_comeJailbreakFirst() {
        #expect(integrity(canWrite: true, debugged: true).findings() == [.jailbreak, .debugger])
    }

    @Test func onTheSimulatorWithoutTheDebuggerCheck_theRealDetectorFindsNothing() {
        #expect(DeviceIntegrity(checksDebugger: false).findings().isEmpty)
    }
}
