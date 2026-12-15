import SwiftUI
import UIKit

/// Every color of the Grafito palette. Each case is the name of a color set in
/// `Colors.xcassets`, which holds the light and the dark value.
public enum ColorToken: String, CaseIterable, Sendable {
    case ink
    case action
    case onAction
    case hero
    case onHero
    case accent
    case onAccent
    case info
    case muted
    case soft
    case line
    case background
    case surface
    case danger
    case dangerSurface

    public var color: Color {
        // `bundle: .module` loads from this package's resources, not from the app's.
        Color(rawValue, bundle: .module)
    }

    /// The same color for UIKit views.
    public var uiColor: UIColor {
        UIColor(named: rawValue, in: .module, compatibleWith: nil) ?? .label
    }
}

extension Color {
    /// Main text and icons.
    public static let ink = ColorToken.ink.color
    /// Fill of the main action. Text on it uses `onAction`.
    public static let action = ColorToken.action.color
    public static let onAction = ColorToken.onAction.color
    /// Balance card. Text on it uses `onHero`.
    public static let hero = ColorToken.hero.color
    public static let onHero = ColorToken.onHero.color
    /// Small highlights. Fill only, with `onAccent` text (low contrast on light).
    public static let accent = ColorToken.accent.color
    public static let onAccent = ColorToken.onAccent.color
    /// Charts and information.
    public static let info = ColorToken.info.color
    /// Secondary text.
    public static let muted = ColorToken.muted.color
    /// Icon backgrounds and the secondary button.
    public static let soft = ColorToken.soft.color
    /// Borders and dividers.
    public static let line = ColorToken.line.color
    /// Screen background.
    public static let background = ColorToken.background.color
    /// Cards and fields.
    public static let surface = ColorToken.surface.color
    /// Errors and alerts: text/icon on `dangerSurface`.
    public static let danger = ColorToken.danger.color
    public static let dangerSurface = ColorToken.dangerSurface.color
}
