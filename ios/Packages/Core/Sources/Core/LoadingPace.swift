/// How long a loading indicator stays once it shows, so a fast answer does not look like a flicker.
/// The app uses `.readable`; tests and previews use `.instant`, the default, so they never wait.
public struct LoadingPace: Sendable, Equatable {
    public let minimum: Duration

    public init(minimum: Duration) {
        self.minimum = minimum
    }

    public static let instant = LoadingPace(minimum: .zero)
    public static let readable = LoadingPace(minimum: .seconds(1))

    /// Waits what is left of the minimum for an indicator shown since `started` (now, by default).
    public func pause(since started: ContinuousClock.Instant = .now) async {
        let remaining = minimum - (ContinuousClock.now - started)
        if remaining > .zero { try? await Task.sleep(for: remaining) }
    }

    /// Runs `work` and returns its value, or throws its error, no sooner than `minimum`.
    public func hold<Value: Sendable>(
        isolation: isolated (any Actor)? = #isolation,
        _ work: () async throws -> Value
    ) async throws -> Value {
        let clock = ContinuousClock()
        let started = clock.now
        let result: Result<Value, any Error>
        do {
            result = .success(try await work())
        } catch {
            result = .failure(error)
        }
        await pause(since: started)
        return try result.get()
    }
}
