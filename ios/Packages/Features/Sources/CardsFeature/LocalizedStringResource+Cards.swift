import Foundation

extension LocalizedStringResource {
    /// A text from CardsFeature's own String Catalog.
    static func cards(_ key: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(key, bundle: .atURL(Bundle.module.bundleURL))
    }
}
