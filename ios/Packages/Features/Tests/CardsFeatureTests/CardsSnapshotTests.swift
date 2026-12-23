import DesignSystem
import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import CardsFeature

/// The cards section, in Spanish and at the largest text size.
@MainActor
@Suite(.serialized)
struct CardsSnapshotTests {
    init() {
        DesignSystem.registerFonts()
    }

    @Test func cards() async {
        let model = CardsModel(cards: FakeCards(), masker: FakeMasker(), stepUp: FakeStepUp(.confirmed))
        await model.load()
        for style in ScreenStyle.allCases { assertScreen(CardsView(model: model), style) }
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
