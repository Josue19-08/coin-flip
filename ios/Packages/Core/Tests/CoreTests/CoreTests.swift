import Testing

@testable import Core

@Test func moduleNameIsCore() {
    #expect(CoreInfo.moduleName == "Core")
}
