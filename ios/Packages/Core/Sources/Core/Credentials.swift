/// What the user types to sign in. Printing it never shows the password.
public struct Credentials: Equatable, Sendable, CustomStringConvertible {
    public let username: String
    public let password: String

    public init(username: String, password: String) {
        self.username = username
        self.password = password
    }

    public var description: String { "Credentials(username: \(username), password: redacted)" }
}
