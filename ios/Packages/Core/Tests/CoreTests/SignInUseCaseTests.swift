import Foundation
import Testing

@testable import Core

private struct FakeAuthRepository: AuthRepository {
    let result: Result<AuthTokens, Error>

    func signIn(_ credentials: Credentials) async throws -> AuthTokens {
        try result.get()
    }
}

private actor SpySessionStore: SessionStore {
    private(set) var saved: [AuthTokens] = []
    let failing: Bool

    init(failing: Bool = false) { self.failing = failing }

    private(set) var usernames: [String] = []

    func startSession(_ tokens: AuthTokens, username: String) async throws {
        if failing { throw NSError(domain: "keychain", code: -1) }
        saved.append(tokens)
        usernames.append(username)
    }

    func clear() async throws { saved = [] }
}

struct SignInUseCaseTests {
    private let tokens = AuthTokens(accessToken: "access", refreshToken: "refresh", accessTokenLifetime: 900)
    private let credentials = Credentials(username: "alex.demo", password: "coinflip-demo")

    @Test func execute_whenTheServerAccepts_keepsTheSession() async throws {
        let session = SpySessionStore()
        let useCase = SignInUseCase(auth: FakeAuthRepository(result: .success(tokens)), session: session)

        try await useCase.execute(credentials)

        #expect(await session.saved == [tokens])
        #expect(await session.usernames == ["alex.demo"])
    }

    @Test func execute_whenTheServerRejects_keepsNothingAndThrowsTheSameError() async {
        let session = SpySessionStore()
        let auth = FakeAuthRepository(result: .failure(SignInError.invalidCredentials))
        let useCase = SignInUseCase(auth: auth, session: session)

        await #expect(throws: SignInError.invalidCredentials) {
            try await useCase.execute(credentials)
        }
        #expect(await session.saved.isEmpty)
    }

    @Test func execute_whenSomethingUnknownFails_throwsAnUnexpectedSignInError() async {
        let auth = FakeAuthRepository(result: .failure(NSError(domain: "boom", code: 1)))
        let useCase = SignInUseCase(auth: auth, session: SpySessionStore())

        await #expect(throws: SignInError.failed(.unexpected)) {
            try await useCase.execute(credentials)
        }
    }

    @Test func execute_whenTheSessionCannotBeSaved_throwsAnUnexpectedSignInError() async {
        let useCase = SignInUseCase(
            auth: FakeAuthRepository(result: .success(tokens)),
            session: SpySessionStore(failing: true)
        )

        await #expect(throws: SignInError.failed(.unexpected)) {
            try await useCase.execute(credentials)
        }
    }

    @Test func credentials_whenPrinted_hideThePassword() {
        #expect(!"\(credentials)".contains("coinflip-demo"))
        #expect(!String(reflecting: credentials).contains("coinflip-demo"))
    }

    @Test(arguments: ["en", "es"])
    func invalidCredentials_hasATranslatedMessage(language: String) throws {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))
        let key = SignInError.invalidCredentials.feedback.text.key

        #expect(NSLocalizedString(key, bundle: bundle, comment: "") != key)
    }

    @Test func failedSignIn_usesTheMessageOfItsAppError() {
        #expect(SignInError.failed(.offline).feedback == AppError.offline.feedback)
    }
}
