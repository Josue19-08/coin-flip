import Testing

@testable import AccountsFeature

@Test func moduleNameIsAccountsFeature() {
    #expect(AccountsFeatureInfo.moduleName == "AccountsFeature")
}
