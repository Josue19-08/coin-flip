import Core
import Foundation
import Testing

@testable import AppSecurity

/// A fake server that counts how many times it is asked, and answers after a short wait
/// (so other requests arrive while the first one is still waiting).
private actor FakeRemote: AccessTokenRefreshing {
    private(set) var calls = 0
    private let result: Result<AuthTokens, AppError>

    init(
        _ result: Result<AuthTokens, AppError> = .success(
            AuthTokens(accessToken: "access-2", refreshToken: "refresh-2", accessTokenLifetime: 900)
        )
    ) {
        self.result = result
    }

    func refreshTokens(using refreshToken: String) async throws -> AuthTokens {
        calls += 1
        try await Task.sleep(for: .milliseconds(200))
        return try result.get()
    }
}

struct SessionRefresherTests {
    private let tokens = AuthTokens(accessToken: "access-1", refreshToken: "refresh-1", accessTokenLifetime: 900)

    private func makeStore() async throws -> SessionTokenStore {
        let store = SessionTokenStore(secrets: InMemorySecretStore(), biometricKeys: InMemoryBiometricKeyStore())
        try await store.startSession(tokens, username: "alex.demo")
        return store
    }

    @Test func tenConcurrentRequests_askTheServerOnce() async throws {
        let remote = FakeRemote()
        let refresher = SessionRefresher(store: try await makeStore(), remote: remote)

        let results = try await withThrowingTaskGroup(of: String.self) { group in
            for _ in 0..<10 {
                group.addTask { try await refresher.refreshedAccessToken() }
            }
            return try await group.reduce(into: []) { $0.append($1) }
        }

        #expect(await remote.calls == 1)
        #expect(results == Array(repeating: "access-2", count: 10))
    }

    @Test func refresh_keepsBothNewTokens() async throws {
        let store = try await makeStore()
        let refresher = SessionRefresher(store: store, remote: FakeRemote())

        _ = try await refresher.refreshedAccessToken()

        #expect(await store.accessToken() == "access-2")
        #expect(try await store.refreshToken() == "refresh-2")
    }

    @Test func twoRefreshesOneAfterTheOther_askTheServerTwice() async throws {
        let remote = FakeRemote()
        let refresher = SessionRefresher(store: try await makeStore(), remote: remote)

        _ = try await refresher.refreshedAccessToken()
        _ = try await refresher.refreshedAccessToken()

        #expect(await remote.calls == 2)
    }

    @Test func whenTheServerRejectsTheRefreshToken_theSessionIsClearedForEveryone() async throws {
        let store = try await makeStore()
        let refresher = SessionRefresher(store: store, remote: FakeRemote(.failure(.sessionExpired)))

        await withThrowingTaskGroup(of: String.self) { group in
            for _ in 0..<3 {
                group.addTask { try await refresher.refreshedAccessToken() }
            }
            var failures = 0
            while let result = await group.nextResult() {
                if case .failure(let error) = result, error as? AppError == .sessionExpired { failures += 1 }
            }
            #expect(failures == 3)
        }

        #expect(await store.accessToken() == nil)
        #expect(try await store.refreshToken() == nil)
    }

    @Test func whenOffline_theSessionIsKept() async throws {
        let store = try await makeStore()
        let refresher = SessionRefresher(store: store, remote: FakeRemote(.failure(.offline)))

        await #expect(throws: AppError.offline) {
            try await refresher.refreshedAccessToken()
        }

        #expect(try await store.refreshToken() == "refresh-1")
    }

    @Test func withoutARefreshToken_throwsSessionExpiredWithoutAskingTheServer() async throws {
        let remote = FakeRemote()
        let refresher = SessionRefresher(
            store: SessionTokenStore(secrets: InMemorySecretStore(), biometricKeys: InMemoryBiometricKeyStore()),
            remote: remote)

        await #expect(throws: AppError.sessionExpired) {
            try await refresher.refreshedAccessToken()
        }

        #expect(await remote.calls == 0)
    }
}
