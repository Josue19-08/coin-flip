import Foundation
import Testing

@testable import Core

/// Nothing sensitive leaves a value by printing it (RNF-06), whichever way it is printed.
struct SensitiveValueTests {
    private static let secret = "9999000011112222"

    private static let values: [any SensitiveValue] = [
        AuthTokens(accessToken: secret, refreshToken: secret, accessTokenLifetime: 900),
        Credentials(username: "alex.demo", password: secret),
        Account(id: "acc-1", name: "Everyday", number: secret, balance: 10, currency: "USD"),
        Beneficiary(id: "ben-1", name: "Sam", accountNumber: secret),
        TransferReceipt(
            id: "tr-1", toName: "Sam", toAccountNumber: secret, amount: 10, currency: "USD", note: nil,
            createdAt: Date(timeIntervalSince1970: 0)),
    ]

    @Test(arguments: values.indices)
    func printingAValue_neverShowsItsSecret(index: Int) {
        let value = Self.values[index]
        var dumped = ""
        dump(value, to: &dumped)

        // Also inside other values, as in an array or an enum case that ends up in a message.
        for text in ["\(value)", String(reflecting: value), "\([value])", "\(Optional(value) as Any)", dumped] {
            #expect(!text.contains(Self.secret))
        }
    }
}
