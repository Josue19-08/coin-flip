import DesignSystem
import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import LoginFeature

/// The welcome screen in both languages: the longer English title must never be cut.
@MainActor
@Suite(.serialized)
struct WelcomeSnapshotTests {
    init() {
        DesignSystem.registerFonts()
    }

    @Test(arguments: ["en_US", "es_ES"])
    func welcome(locale: String) {
        let view = WelcomeView {}
            .environment(\.locale, Locale(identifier: locale))
        assertSnapshot(
            of: view,
            as: .image(precision: 0.99, perceptualPrecision: 0.98, layout: .device(config: .iPhone13)),
            named: locale
        )
    }
}
