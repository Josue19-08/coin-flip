import Foundation

extension LocalizedStringResource {
    /// A text from Core's own String Catalog, so any module can show it in the user's language.
    static func core(_ key: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(key, bundle: .atURL(Bundle.module.bundleURL))
    }
}
