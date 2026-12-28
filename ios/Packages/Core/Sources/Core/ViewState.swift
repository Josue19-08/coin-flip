/// The state of a screen that loads a value. It is always exactly one of these cases.
public enum ViewState<Value: Equatable & Sendable>: Equatable, Sendable {
    /// Nothing has been requested yet.
    case idle
    case loading
    case loaded(Value)
    /// The request succeeded but there is nothing to show.
    case empty
    case failed(FeedbackMessage)
}

extension ViewState {
    /// Content is on screen: a reload keeps it there and shows no loading indicator.
    public var isLoaded: Bool {
        if case .loaded = self { true } else { false }
    }
}
