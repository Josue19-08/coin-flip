import Foundation
import Testing

@testable import Core

@Test(arguments: AppError.allCases, ["en", "es"])
func everyError_hasATranslatedMessage(error: AppError, language: String) throws {
    let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
    let bundle = try #require(Bundle(path: path))
    let key = error.feedback.text.key

    let message = NSLocalizedString(key, bundle: bundle, comment: "")

    #expect(message != key, "\(key) missing in \(language)")
}

@Test func errors_haveDifferentMessages() {
    let keys = AppError.allCases.map(\.feedback.text.key)

    #expect(Set(keys).count == AppError.allCases.count)
}

@Test(arguments: AppError.allCases)
func errorFeedback_isMarkedAsError(error: AppError) {
    #expect(error.feedback.kind == .error)
}
