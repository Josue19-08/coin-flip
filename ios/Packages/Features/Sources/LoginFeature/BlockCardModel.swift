import Core
import Observation

/// Blocking a card from the sign-in screen, without a session (RF-14, #45).
///
/// Only blocking is offered. The result never says whether the data matched, because the
/// server does not say either (OWASP API2: no enumeration).
@MainActor @Observable
public final class BlockCardModel {
    public var username = ""
    public var last4 = ""
    public private(set) var isSending = false
    public private(set) var error: FeedbackMessage?
    /// The request was received; the result screen shows the neutral message.
    public private(set) var isDone = false

    private let blocker: any PublicCardBlocking

    public init(blocker: any PublicCardBlocking) {
        self.blocker = blocker
    }

    public var canSend: Bool {
        !username.trimmingCharacters(in: .whitespaces).isEmpty && last4.wholeMatch(of: /[0-9]{4}/) != nil && !isSending
    }

    public func send() async {
        guard canSend else { return }
        isSending = true
        error = nil
        defer { isSending = false }
        do {
            try await blocker.blockCard(username: username.trimmingCharacters(in: .whitespaces), last4: last4)
            isDone = true
        } catch PublicBlockError.tooManyAttempts {
            error = FeedbackMessage(kind: .error, text: .login("block.error.too-many"))
        } catch PublicBlockError.failed(let appError) {
            error = appError.feedback
        } catch {
            self.error = AppError.unexpected.feedback
        }
    }
}
