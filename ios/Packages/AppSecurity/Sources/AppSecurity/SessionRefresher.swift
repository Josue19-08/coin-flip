import Core

/// Gets a new access token when the current one has expired.
///
/// Many requests can find the token expired at the same moment. They all call
/// `refreshedAccessToken()`; the first one starts the refresh and keeps the running `Task`,
/// the rest wait for that same `Task`. The server is asked once, which matters because it rotates
/// the refresh token: a second refresh with the same token would end the session.
public actor SessionRefresher: AccessTokenProviding {
    private let store: any TokenStore
    private let remote: any AccessTokenRefreshing
    /// The refresh that is running right now, if any.
    private var inFlight: Task<String, Error>?

    public init(store: any TokenStore, remote: any AccessTokenRefreshing) {
        self.store = store
        self.remote = remote
    }

    /// The access token in memory, or a refreshed one after a relaunch.
    public func validAccessToken() async throws -> String {
        if let current = await store.accessToken() { return current }
        return try await refreshedAccessToken()
    }

    /// The new access token. Throws `AppError.sessionExpired` when the user must sign in again;
    /// any other failure (offline, server down) keeps the session so the user can retry.
    public func refreshedAccessToken() async throws -> String {
        if let inFlight {
            return try await inFlight.value
        }
        // The task is stored BEFORE the first `await`: an actor lets other calls in while this one
        // waits, and they must find it.
        let task = Task { try await self.refresh() }
        inFlight = task
        defer { inFlight = nil }
        return try await task.value
    }

    private func refresh() async throws -> String {
        guard let refreshToken = try await store.refreshToken() else {
            throw AppError.sessionExpired
        }
        do {
            let tokens = try await remote.refreshTokens(using: refreshToken)
            try await store.save(tokens)
            return tokens.accessToken
        } catch AppError.sessionExpired {
            try await store.clear()
            throw AppError.sessionExpired
        }
    }
}
