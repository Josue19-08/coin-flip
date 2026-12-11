import Testing

@testable import Core

@Test func authTokens_whenPrinted_hideTheTokens() {
    let tokens = AuthTokens(accessToken: "secret-a", refreshToken: "secret-r", accessTokenLifetime: 900)

    #expect(!"\(tokens)".contains("secret"))
    #expect(!String(reflecting: tokens).contains("secret"))
}
