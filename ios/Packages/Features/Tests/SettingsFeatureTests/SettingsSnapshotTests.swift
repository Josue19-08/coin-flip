import AppSecurity
import Core
import DesignSystem
import Foundation
import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import SettingsFeature

/// Snapshot tests of the Settings screen, including the largest text size.
@MainActor
@Suite(.serialized)
struct SettingsSnapshotTests {
    init() {
        DesignSystem.registerFonts()
    }

    private static let locale = Locale(identifier: "en_US")

    private func makeTab() -> SettingsTab {
        SettingsTab(
            profile: UserProfile(displayName: "Daniela Rojas"), biometricKind: .faceID, hasPin: true,
            onSignOut: {}, onForgetDevice: {})
    }

    private func assertScreen(
        dark: Bool = false,
        largeText: Bool = false,
        named name: String,
        fileID: StaticString = #fileID,
        file: StaticString = #filePath,
        testName: String = #function,
        line: UInt = #line,
        column: UInt = #column
    ) {
        let preferences = AppPreferences(
            defaults: UserDefaults(suiteName: "settings-snapshots") ?? .standard, systemLocale: Self.locale)
        let screen = makeTab()
            .environment(preferences)
            .environment(\.locale, Self.locale)
            .environment(\.dynamicTypeSize, largeText ? .accessibility3 : .large)
            .preferredColorScheme(dark ? .dark : .light)
        assertSnapshot(
            of: screen,
            as: .image(
                precision: 0.99,
                perceptualPrecision: 0.98,
                layout: .device(config: .iPhone13),
                traits: UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
            ),
            named: name,
            fileID: fileID, file: file, testName: testName, line: line, column: column
        )
    }

    @Test func settings() {
        assertScreen(named: "light")
        assertScreen(dark: true, named: "dark")
        assertScreen(largeText: true, named: "large-text")
    }
}
