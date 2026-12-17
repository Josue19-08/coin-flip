import Foundation
import Testing

@testable import AppSecurity

struct PinStoreTests {
    let secrets = InMemorySecretStore()

    /// Few iterations keep the tests fast; the rules do not depend on the count.
    private func makeStore() -> PinStore {
        PinStore(secrets: secrets, iterations: 1_000)
    }

    // MARK: Creating

    @Test(arguments: ["", "12345", "1234567", "12a456", "12 456", "١٢٣٤٥٦"])
    func create_rejectsAnythingButSixDigits(pin: String) async {
        await #expect(throws: PinError.invalidFormat) { try await makeStore().create(pin) }
    }

    @Test(arguments: ["000000", "777777", "123456", "456789", "654321", "987654"])
    func create_rejectsRepeatedOrSequentialPins(pin: String) async {
        await #expect(throws: PinError.tooSimple) { try await makeStore().create(pin) }
    }

    @Test(arguments: ["112233", "135790", "120456", "246810"])
    func create_acceptsOtherPins(pin: String) async throws {
        let store = makeStore()
        try await store.create(pin)
        #expect(try await store.hasPin())
    }

    @Test func theStoredValueNeverContainsThePin() async throws {
        try await makeStore().create("408215")

        let stored = try #require(try secrets.value(for: PinStore.pinKey))
        #expect(stored.range(of: Data("408215".utf8)) == nil)
        #expect(String(bytes: stored, encoding: .utf8)?.contains("408215") != true)
    }

    @Test func theSamePinTwice_getsADifferentSaltAndHash() async throws {
        let store = makeStore()
        try await store.create("408215")
        let first = try #require(try secrets.value(for: PinStore.pinKey))
        try await store.create("408215")
        let second = try #require(try secrets.value(for: PinStore.pinKey))

        #expect(first != second)
    }

    // MARK: Verifying

    @Test func theRightPin_isCorrect() async throws {
        let store = makeStore()
        try await store.create("408215")

        #expect(try await store.verify("408215") == .correct)
    }

    @Test func threeWrongPins_lockOutAndRemoveThePin() async throws {
        let store = makeStore()
        try await store.create("408215")

        #expect(try await store.verify("000001") == .wrong(attemptsLeft: 2))
        #expect(try await store.verify("000002") == .wrong(attemptsLeft: 1))
        #expect(try await store.verify("000003") == .lockedOut)
        #expect(try await !store.hasPin())
        #expect(secrets.keys.isEmpty)
    }

    @Test func theRightPin_resetsTheFailureCount() async throws {
        let store = makeStore()
        try await store.create("408215")
        _ = try await store.verify("000001")
        _ = try await store.verify("000002")

        _ = try await store.verify("408215")

        #expect(try await store.verify("000003") == .wrong(attemptsLeft: 2))
    }

    @Test func closingTheApp_doesNotResetTheFailureCount() async throws {
        try await makeStore().create("408215")
        _ = try await makeStore().verify("000001")
        _ = try await makeStore().verify("000002")

        #expect(try await makeStore().verify("000003") == .lockedOut)
    }

    @Test func verifyingWithoutAPin_throws() async {
        await #expect(throws: PinError.notSet) { try await makeStore().verify("408215") }
    }

    @Test func remove_forgetsThePinAndTheCount() async throws {
        let store = makeStore()
        try await store.create("408215")
        _ = try await store.verify("000001")

        try await store.remove()

        #expect(secrets.keys.isEmpty)
    }

    // MARK: Vault key (ADR-013)

    @Test func theRightPin_returnsTheVaultKeyItKeeps() async throws {
        let store = makeStore()
        let key = Data((0..<32).map { UInt8($0) })
        try await store.create("408215", protecting: key)

        #expect(try await store.vaultKey(unlockedBy: "408215") == key)
        let stored = try #require(try secrets.value(for: PinStore.pinKey))
        #expect(stored.range(of: key) == nil)
    }

    @Test func aWrongPin_cannotOpenTheVaultKey() async throws {
        let store = makeStore()
        try await store.create("408215", protecting: Data(repeating: 1, count: 32))

        await #expect(throws: (any Error).self) { try await store.vaultKey(unlockedBy: "408216") }
    }

    @Test func aPinWithoutAKey_returnsNoKey() async throws {
        let store = makeStore()
        try await store.create("408215")

        #expect(try await store.vaultKey(unlockedBy: "408215") == nil)
    }

    // MARK: Crypto

    @Test func pbkdf2_matchesAKnownVector() {
        // PBKDF2-HMAC-SHA256, password "password", salt "salt", 1 iteration, 32 bytes.
        let expected = "120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b"

        let hash = PinStore.hash("password", salt: Data("salt".utf8), iterations: 1)

        #expect(hash.map { String(format: "%02x", $0) }.joined() == expected)
    }

    @Test func constantTimeEquals_comparesWholeValues() {
        #expect(PinStore.constantTimeEquals(Data([1, 2, 3]), Data([1, 2, 3])))
        #expect(!PinStore.constantTimeEquals(Data([1, 2, 3]), Data([1, 2, 4])))
        #expect(!PinStore.constantTimeEquals(Data([1, 2, 3]), Data([1, 2])))
    }
}
