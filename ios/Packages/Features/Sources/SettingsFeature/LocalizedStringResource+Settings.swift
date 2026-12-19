import Foundation

extension LocalizedStringResource {
    /// A text from SettingsFeature's own String Catalog.
    static func settings(_ key: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(key, bundle: .atURL(Bundle.module.bundleURL))
    }
}
