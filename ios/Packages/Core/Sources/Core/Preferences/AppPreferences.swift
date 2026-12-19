import Foundation
import Observation

/// The language the app shows. `system` follows the iPhone's language.
public enum AppLanguage: String, CaseIterable, Sendable {
    case system
    case english = "en"
    case spanish = "es"
}

/// Which screen edge holds the quick panel's tab. The user picks it in Settings.
public enum QuickAccessEdge: String, CaseIterable, Sendable {
    case leading, trailing

    /// The `@AppStorage` key shared by the panel and Settings.
    public static let storageKey = "quickAccess.edge"
}

/// What the user chose in Settings and the app remembers between launches.
///
/// The language applies at once: the root view puts `locale` into the SwiftUI environment, and every
/// screen redraws in it, with no restart. The choice is also written as the app's language for iOS,
/// so texts built outside a view (a Face ID reason, say) follow it from the next launch.
@MainActor @Observable
public final class AppPreferences {
    public var language: AppLanguage {
        didSet {
            guard language != oldValue else { return }
            defaults.set(language.rawValue, forKey: Self.languageKey)
            Self.rememberForNextLaunch(language, in: defaults)
        }
    }

    public static let languageKey = "app.language"
    private let defaults: UserDefaults
    private let systemLocale: Locale

    /// `systemLocale` is the iPhone's locale; tests pass a fixed one.
    public init(defaults: UserDefaults = .standard, systemLocale: Locale = .autoupdatingCurrent) {
        self.defaults = defaults
        self.systemLocale = systemLocale
        language = defaults.string(forKey: Self.languageKey).flatMap(AppLanguage.init(rawValue:)) ?? .system
    }

    /// The locale for the whole app: the chosen language with the iPhone's region, so dates and
    /// numbers keep the formats the user is used to.
    public var locale: Locale {
        guard language != .system else { return systemLocale }
        var components = Locale.Components(locale: systemLocale)
        components.languageComponents.languageCode = Locale.LanguageCode(language.rawValue)
        return Locale(components: components)
    }

    /// The two-letter code of the language on screen, e.g. "ES".
    public var languageCode: String {
        let code = language == .system ? systemLocale.language.languageCode?.identifier : language.rawValue
        return (code ?? "en").prefix(2).uppercased()
    }

    /// The other language, for the one-tap "ES"/"EN" button of the sign-in screens.
    public func toggleLanguage() {
        language = languageCode == "ES" ? .english : .spanish
    }

    private static func rememberForNextLaunch(_ language: AppLanguage, in defaults: UserDefaults) {
        if language == .system {
            defaults.removeObject(forKey: "AppleLanguages")
        } else {
            defaults.set([language.rawValue], forKey: "AppleLanguages")
        }
    }
}

extension LocalizedStringResource {
    /// This text as a `String` in `locale`, for text built outside a view. (`Text` and the other
    /// views read the environment's locale by themselves.)
    public func string(in locale: Locale) -> String {
        var copy = self
        copy.locale = locale
        return String(localized: copy)
    }
}
