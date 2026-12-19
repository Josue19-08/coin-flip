import AppSecurity
import Testing

@testable import SettingsFeature

struct SecurityOverviewTests {
    @Test func faceID_isShownAsOn() {
        let overview = SecurityOverview(biometricKind: .faceID, hasPin: true)

        #expect(overview.biometricSymbol == "faceid")
        #expect(overview.biometricValue.key == "settings.on")
        #expect(overview.biometricTitle.key == "settings.faceid")
    }

    @Test func touchID_hasItsOwnNameAndIcon() {
        let overview = SecurityOverview(biometricKind: .touchID, hasPin: true)

        #expect(overview.biometricSymbol == "touchid")
        #expect(overview.biometricTitle.key == "settings.touchid")
    }

    @Test func noSensor_isShownAsNotSetUp() {
        let overview = SecurityOverview(biometricKind: .none, hasPin: false)

        #expect(overview.biometricValue.key == "settings.unavailable")
        #expect(overview.pinValue.key == "settings.pin.missing")
    }

    @Test func aPin_isShownAsCreated() {
        #expect(SecurityOverview(biometricKind: .faceID, hasPin: true).pinValue.key == "settings.pin.set")
    }

    @Test func theVersion_readsTheBundle() {
        let version = AppVersion(short: "2.3", build: "41")

        #expect(version.short == "2.3")
        #expect(version.build == "41")
    }
}
