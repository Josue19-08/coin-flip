import Core

/// Hides everything but the last four; the real masking has its own tests in `LegacyMasking`.
struct FakeMasker: AccountMasker {
    func maskedAccountNumber(_ number: String) -> String { "•••• \(number.suffix(4))" }
    func maskedCardNumber(_ number: String) -> String { "•••• •••• •••• \(number.suffix(4))" }
}
