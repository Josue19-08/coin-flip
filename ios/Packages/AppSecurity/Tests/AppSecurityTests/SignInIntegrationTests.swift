import Core
import Foundation
import Testing

@testable import AppSecurity

private struct FakeAuthRepository: AuthRepository {
    func signIn(_ credentials: Credentials) async throws -> AuthTokens {
        AuthTokens(accessToken: "access-1", refreshToken: "refresh-1", accessTokenLifetime: 900)
    }
}

@Test func signIn_keepsTheRefreshTokenOnTheDeviceAndTheAccessTokenInMemory() async throws {
    let secrets = InMemorySecretStore()
    let store = SessionTokenStore(secrets: secrets, biometricKeys: InMemoryBiometricKeyStore())
    let useCase = SignInUseCase(auth: FakeAuthRepository(), session: store)

    try await useCase.execute(Credentials(username: "alex.demo", password: "coinflip-demo"))

    #expect(await store.accessToken() == "access-1")
    #expect(try await store.refreshToken() == "refresh-1")
    #expect(secrets.keys.contains(SessionTokenStore.sealedTokenKey))
}
