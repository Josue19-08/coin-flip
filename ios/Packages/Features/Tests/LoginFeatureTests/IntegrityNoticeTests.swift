import AppSecurity
import Testing

@testable import LoginFeature

struct FakeIntegrity: IntegrityChecking {
    var found: [IntegrityFinding] = []
    func findings() -> [IntegrityFinding] { found }
}

@MainActor
struct IntegrityNoticeTests {
    @Test func aStockDevice_showsNoWarning() {
        let notice = IntegrityNotice(checker: FakeIntegrity())

        notice.check()

        #expect(notice.finding == nil)
    }

    @Test func aJailbrokenDevice_warnsWithTheMostSeriousFinding() {
        let notice = IntegrityNotice(checker: FakeIntegrity(found: [.jailbreak, .debugger]))

        notice.check()

        #expect(notice.finding == .jailbreak)
    }

    @Test func onceDismissed_theWarningDoesNotComeBackInTheSameLaunch() {
        let notice = IntegrityNotice(checker: FakeIntegrity(found: [.debugger]))
        notice.check()

        notice.dismiss()
        notice.check()

        #expect(notice.finding == nil)
    }

    @Test func theWarningNeverBlocksTheSessionFlow() async throws {
        let notice = IntegrityNotice(checker: FakeIntegrity(found: [.jailbreak]))
        notice.check()
        let harness = try await savedSession()

        await harness.flow.unlock()

        #expect(notice.finding == .jailbreak)
        #expect(harness.flow.route == .ready)
    }
}
