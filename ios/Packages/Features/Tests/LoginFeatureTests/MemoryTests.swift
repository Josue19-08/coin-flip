import Testing

@testable import LoginFeature

/// Retain-cycle regressions (RNF-03): each screen's owner must go away with its last reference.
///
/// The session flow keeps its models and each model keeps closures that call the flow. Without
/// `[weak self]` in those closures they keep each other alive for ever, session included.
@MainActor
struct MemoryTests {
    @Test func theSessionFlow_isReleased_withItsSignInModel() async {
        weak var released: SessionFlow?
        do {
            let harness = FlowHarness()
            await harness.flow.start()
            harness.flow.showSignIn()
            #expect(harness.flow.login != nil)
            released = harness.flow
        }

        #expect(released == nil)
    }

    @Test func theSessionFlow_isReleased_withItsPinModel() async throws {
        weak var released: SessionFlow?
        do {
            let harness = try await savedSession()
            harness.flow.showPinEntry()
            #expect(harness.flow.pinUnlock != nil)
            released = harness.flow
        }

        #expect(released == nil)
    }
}
