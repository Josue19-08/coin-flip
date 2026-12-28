import Observation

/// Loads any list page by page with a cursor (#29): transactions now, beneficiaries later.
///
/// `loadNext()` does nothing while a page is on its way or after the last one, so a scroll that
/// asks twice never duplicates items. `reset()` starts again, e.g. when the filters change.
@MainActor @Observable
public final class Paginator<Item: Identifiable & Sendable> {
    public private(set) var items: [Item] = []
    public private(set) var isLoading = false
    public private(set) var hasMore = true
    /// The last failure; cleared by the next attempt.
    public private(set) var error: AppError?

    private var cursor: String?
    /// Bumped by `reset()`, so a page requested before it is thrown away when it arrives.
    private var generation = 0
    private let fetch: @Sendable (String?) async throws -> Page<Item>

    /// `fetch` receives the cursor (`nil` for the first page) and throws `AppError`.
    private let pace: LoadingPace

    public init(pace: LoadingPace = .instant, fetch: @escaping @Sendable (String?) async throws -> Page<Item>) {
        self.pace = pace
        self.fetch = fetch
    }

    public func loadNext() async {
        guard hasMore, !isLoading else { return }
        isLoading = true
        error = nil
        let started = generation
        defer { if started == generation { isLoading = false } }
        do {
            let page = try await pace.hold { try await fetch(cursor) }
            guard started == generation else { return }
            items += page.items
            cursor = page.nextCursor
            hasMore = page.nextCursor != nil
        } catch {
            guard started == generation else { return }
            self.error = error as? AppError ?? .unexpected
        }
    }

    public func reset() {
        generation += 1
        items = []
        cursor = nil
        hasMore = true
        isLoading = false
        error = nil
    }
}
