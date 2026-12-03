import Testing

@testable import Core

@Test func loadedState_withSameValue_isEqual() {
    let state = ViewState.loaded(42)

    #expect(state == .loaded(42))
    #expect(state != .loaded(7))
    #expect(state != .loading)
}

@Test func failedState_keepsItsMessage() {
    let message = FeedbackMessage(kind: .error, text: "any")
    let state = ViewState<Int>.failed(message)

    #expect(state == .failed(message))
    #expect(state != .empty)
}
