import SwiftUI
import Testing
import UIKit

@testable import DesignSystem

@Test func moduleNameIsDesignSystem() {
    #expect(DesignSystemInfo.moduleName == "DesignSystem")
}

@Test(arguments: ColorToken.allCases)
func colorTokenExistsInCatalog(token: ColorToken) {
    let color = UIColor(named: token.rawValue, in: .module, compatibleWith: nil)
    #expect(color != nil, "Missing color set \(token.rawValue)")
}

@Test func colorsHaveDifferentLightAndDarkValues() throws {
    for token in [ColorToken.ink, .background, .surface, .muted] {
        let color = try #require(UIColor(named: token.rawValue, in: .module, compatibleWith: nil))
        let light = color.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
        let dark = color.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
        #expect(light != dark, "\(token.rawValue) must change in dark mode")
    }
}

@Test(arguments: FontFile.allCases)
func bundledFontsAreRegistered(file: FontFile) {
    DesignSystem.registerFonts()
    #expect(UIFont(name: file.rawValue, size: 17) != nil, "Font \(file.rawValue) did not register")
}

private func localizedBundle(_ language: String) throws -> Bundle {
    let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
    return try #require(Bundle(path: path))
}

@Test(arguments: ["common.loading", "common.password.show", "common.password.hide"])
func commonStringsExistInEnglishAndSpanish(key: String) throws {
    let english = NSLocalizedString(key, bundle: try localizedBundle("en"), comment: "")
    let spanish = NSLocalizedString(key, bundle: try localizedBundle("es"), comment: "")
    #expect(english != key, "\(key) missing in en")
    #expect(spanish != key, "\(key) missing in es")
    #expect(english != spanish)
}
