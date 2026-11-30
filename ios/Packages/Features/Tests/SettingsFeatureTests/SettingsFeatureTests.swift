import Testing

@testable import SettingsFeature

@Test func moduleNameIsSettingsFeature() {
    #expect(SettingsFeatureInfo.moduleName == "SettingsFeature")
}
