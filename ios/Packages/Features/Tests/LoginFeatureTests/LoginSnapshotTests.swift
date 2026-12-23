import AppSecurity
import Core
import DesignSystem
import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import LoginFeature

/// The screens before signing in (E7-08), in Spanish (the longer texts) and at the largest text size.
@MainActor
@Suite(.serialized)
struct LoginSnapshotTests {
    init() {
        DesignSystem.registerFonts()
    }

    @Test func signIn() async throws {
        let model = try #require(try await savedSession().flow.login)
        for style in ScreenStyle.allCases { assertScreen(LoginView(model: model), style) }
    }

    @Test func pin() async throws {
        let harness = try await savedSession()
        harness.flow.showPinEntry()
        let model = try #require(harness.flow.pinUnlock)
        for style in ScreenStyle.allCases { assertScreen(PinEntryView(flow: harness.flow, model: model), style) }
    }

    @Test func help() {
        for style in ScreenStyle.allCases { assertScreen(HelpView(), style) }
    }

    @Test func openAccount() {
        for style in ScreenStyle.allCases { assertScreen(OpenAccountView(), style) }
    }

    private func assertScreen(
        _ view: some View,
        _ style: ScreenStyle,
        fileID: StaticString = #fileID,
        file: StaticString = #filePath,
        testName: String = #function,
        line: UInt = #line,
        column: UInt = #column
    ) {
        let isDark = style == .dark
        assertSnapshot(
            of: NavigationStack { view }
                .environment(\.locale, Locale(identifier: "es_ES"))
                .environment(\.dynamicTypeSize, style == .largeText ? .accessibility3 : .large)
                .preferredColorScheme(isDark ? .dark : .light),
            as: .image(
                precision: 0.99, perceptualPrecision: 0.98, layout: .device(config: .iPhone13),
                traits: UITraitCollection(userInterfaceStyle: isDark ? .dark : .light)),
            named: style.rawValue,
            fileID: fileID, file: file, testName: testName, line: line, column: column
        )
    }
}

private enum ScreenStyle: String, CaseIterable {
    case light, dark
    case largeText = "large-text"
}
