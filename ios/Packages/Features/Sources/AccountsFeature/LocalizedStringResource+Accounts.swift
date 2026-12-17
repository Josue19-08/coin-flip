import Foundation

extension LocalizedStringResource {
    /// A text from AccountsFeature's own String Catalog.
    static func accounts(_ key: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(key, bundle: .atURL(Bundle.module.bundleURL))
    }
}
