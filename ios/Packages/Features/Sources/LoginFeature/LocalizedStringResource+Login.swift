import Foundation

extension LocalizedStringResource {
    /// A text from LoginFeature's own String Catalog.
    static func login(_ key: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(key, bundle: .atURL(Bundle.module.bundleURL))
    }
}
