import Foundation
import Testing

@testable import Core

@MainActor
struct AppPreferencesTests {
    private let spanishPhone = Locale(identifier: "es_CR")

    private func makePreferences(_ suite: String = UUID().uuidString) -> (AppPreferences, UserDefaults) {
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        return (AppPreferences(defaults: defaults, systemLocale: spanishPhone), defaults)
    }

    @Test func byDefault_theAppFollowsTheiPhone() {
        let (preferences, _) = makePreferences()

        #expect(preferences.language == .system)
        #expect(preferences.locale == spanishPhone)
        #expect(preferences.languageCode == "ES")
    }

    @Test func choosingEnglish_changesTheLocale_andKeepsTheRegion() {
        let (preferences, _) = makePreferences()

        preferences.language = .english

        #expect(preferences.locale.language.languageCode?.identifier == "en")
        #expect(preferences.locale.region?.identifier == "CR")
        #expect(preferences.languageCode == "EN")
    }

    @Test func theChoice_isRemembered() {
        let suite = UUID().uuidString
        let (first, defaults) = makePreferences(suite)
        first.language = .english

        let second = AppPreferences(defaults: defaults, systemLocale: spanishPhone)

        #expect(second.language == .english)
    }

    @Test func theChoice_isAlsoWrittenAsTheAppLanguageForTheNextLaunch() {
        let suite = UUID().uuidString
        let (preferences, defaults) = makePreferences(suite)

        preferences.language = .english
        #expect(defaults.stringArray(forKey: "AppleLanguages") == ["en"])

        // Back to "system": the app's own value goes, so iOS falls back to the iPhone's language.
        preferences.language = .system
        #expect(defaults.persistentDomain(forName: suite)?["AppleLanguages"] == nil)
    }

    @Test func theButton_swapsBetweenSpanishAndEnglish() {
        let (preferences, _) = makePreferences()

        preferences.toggleLanguage()
        #expect(preferences.language == .english)

        preferences.toggleLanguage()
        #expect(preferences.language == .spanish)
    }

    @Test func aText_canBeResolvedInTheChosenLanguage() {
        let resource = LocalizedStringResource.core("error.network.offline")

        #expect(resource.string(in: Locale(identifier: "en")) != resource.string(in: Locale(identifier: "es")))
    }
}
