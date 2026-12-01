import CoreText
import Foundation

public enum DesignSystem {
    /// Registers the bundled fonts for this process. Call once at launch.
    ///
    /// A package has no `Info.plist`, so `UIAppFonts` cannot declare its fonts;
    /// they are registered from code instead. Calling it again is harmless.
    public static func registerFonts() {
        let urls = FontFile.allCases.compactMap { file in
            Bundle.module.url(forResource: file.rawValue, withExtension: "ttf")
                ?? Bundle.module.url(
                    forResource: file.rawValue,
                    withExtension: "ttf",
                    subdirectory: "Fonts"
                )
        }
        // Errors are ignored on purpose: "already registered" is the only expected one,
        // and the font tests fail if a font is really missing.
        CTFontManagerRegisterFontURLs(urls as CFArray, .process, true, nil)
    }
}
