import SwiftUI
import UIKit

/// Font files bundled with the module (PostScript names).
public enum FontFile: String, CaseIterable, Sendable {
    case onestRegular = "Onest-Regular"
    case onestMedium = "Onest-Medium"
    case onestSemiBold = "Onest-SemiBold"
    case onestBold = "Onest-Bold"
    case unboundedMedium = "Unbounded-Medium"
    case unboundedSemiBold = "Unbounded-SemiBold"
}

public enum TextWeight: Sendable {
    case regular
    case medium
    case semibold
    case bold

    var file: FontFile {
        switch self {
        case .regular: .onestRegular
        case .medium: .onestMedium
        case .semibold: .onestSemiBold
        case .bold: .onestBold
        }
    }
}

extension Font {
    /// Unbounded: titles and balances. Use sparingly.
    ///
    /// `relativeTo` ties the size to a system text style, so it grows with Dynamic Type.
    public static func display(
        _ size: CGFloat,
        relativeTo style: Font.TextStyle = .title
    ) -> Font {
        .custom(FontFile.unboundedSemiBold.rawValue, size: size, relativeTo: style)
    }

    /// Onest: all running text.
    public static func text(
        _ size: CGFloat,
        weight: TextWeight = .regular,
        relativeTo style: Font.TextStyle = .body
    ) -> Font {
        .custom(weight.file.rawValue, size: size, relativeTo: style)
    }
}

extension UIFont {
    /// Onest for UIKit views. It grows with Dynamic Type when the label adjusts for it
    /// (`adjustsFontForContentSizeCategory`).
    public static func text(
        _ size: CGFloat,
        weight: TextWeight = .regular,
        relativeTo style: UIFont.TextStyle = .body
    ) -> UIFont {
        let base = UIFont(name: weight.file.rawValue, size: size) ?? .systemFont(ofSize: size)
        return UIFontMetrics(forTextStyle: style).scaledFont(for: base)
    }
}
