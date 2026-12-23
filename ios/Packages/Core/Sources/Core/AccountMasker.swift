/// Hides account and card numbers before they reach a screen (RF-07). Features only know this
/// protocol; the app hands them the implementation (ADR-006).
public protocol AccountMasker: Sendable {
    /// "•••• 4821"
    func maskedAccountNumber(_ number: String) -> String
    /// "•••• •••• •••• 9010". Takes a full number or just its last four digits.
    func maskedCardNumber(_ number: String) -> String
}
