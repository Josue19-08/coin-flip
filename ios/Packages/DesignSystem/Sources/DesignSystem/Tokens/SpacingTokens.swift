import CoreGraphics

/// 8-pt grid. Never use a raw number for spacing in a view.
public enum Spacing {
    public static let extraSmall: CGFloat = 4
    public static let small: CGFloat = 8
    public static let medium: CGFloat = 16
    public static let large: CGFloat = 24
    public static let extraLarge: CGFloat = 32
}

/// Corner radii: large rounded corners (cards 20-24, buttons 14-18).
public enum Radius {
    public static let field: CGFloat = 14
    public static let button: CGFloat = 16
    public static let card: CGFloat = 24
}

/// Minimum touch target (Apple HIG and the accessibility standard).
public enum TouchTarget {
    public static let minimum: CGFloat = 44
    /// Height of buttons and fields in the mockups.
    public static let control: CGFloat = 54
}
