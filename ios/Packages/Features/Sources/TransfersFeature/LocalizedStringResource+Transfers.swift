import Foundation

extension LocalizedStringResource {
    /// A text from TransfersFeature's own String Catalog.
    static func transfers(_ key: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(key, bundle: .atURL(Bundle.module.bundleURL))
    }
}
