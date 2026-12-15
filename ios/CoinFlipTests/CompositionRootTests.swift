import Testing

@testable import CoinFlip

@MainActor @Test func compositionRootKnowsEveryModule() {
    let root = CompositionRoot()
    #expect(root.moduleNames.count == 9)
    #expect(root.moduleNames.contains("Core"))
    #expect(root.moduleNames.contains("AppSecurity"))
    #expect(root.moduleNames.contains("DesignSystem"))
}
