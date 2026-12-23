import Core
import DesignSystem
import Foundation
import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import AccountsFeature

/// Snapshot tests of the accounts and transactions screens (E3-07, ADR-012).
///
/// Everything that changes the picture is fixed: device layout, locale, calendar, appearance and
/// data. Run with `record: .all` once after an intended UI change and review the new images.
@MainActor
@Suite(.serialized)
struct AccountsSnapshotTests {
    init() {
        DesignSystem.registerFonts()
    }

    private static let locale = Locale(identifier: "en_US")

    private static var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        calendar.locale = locale
        return calendar
    }

    private static let accounts = [
        Account(
            id: "a", name: "Everyday", number: "CF000000004821", balance: Decimal(string: "8240.17") ?? 0,
            currency: "USD"),
        Account(id: "b", name: "Savings", number: "CF000000009034", balance: 15_600, currency: "USD"),
    ]

    /// Wraps a screen the way the app shows it, with every environment value fixed.
    private func screen(_ view: some View, dark: Bool = false, largeText: Bool = false) -> some View {
        NavigationStack { view }
            .environment(\.locale, Self.locale)
            .environment(\.calendar, Self.utc)
            .environment(\.timeZone, Self.utc.timeZone)
            .environment(\.dynamicTypeSize, largeText ? .accessibility3 : .large)
            .preferredColorScheme(dark ? .dark : .light)
    }

    private func assertScreen(
        _ view: some View,
        dark: Bool = false,
        largeText: Bool = false,
        named name: String,
        fileID: StaticString = #fileID,
        file: StaticString = #filePath,
        testName: String = #function,
        line: UInt = #line,
        column: UInt = #column
    ) {
        assertSnapshot(
            of: screen(view, dark: dark, largeText: largeText),
            as: .image(
                precision: 0.99,
                perceptualPrecision: 0.98,
                layout: .device(config: .iPhone13),
                traits: UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
            ),
            named: name,
            fileID: fileID,
            file: file,
            testName: testName,
            line: line,
            column: column
        )
    }

    // MARK: Accounts

    private func accountsScreen(_ state: ViewState<AccountsSummary>) -> some View {
        AccountsView(model: AccountsViewModel(state: state), masker: FakeMasker()) { _ in }
    }

    @Test func accountsLoaded() {
        assertScreen(accountsScreen(.loaded(AccountsSummary(accounts: Self.accounts))), named: "light")
        assertScreen(accountsScreen(.loaded(AccountsSummary(accounts: Self.accounts))), dark: true, named: "dark")
        assertScreen(
            accountsScreen(.loaded(AccountsSummary(accounts: Self.accounts))),
            largeText: true,
            named: "large-text"
        )
    }

    @Test func accountsLoading() {
        assertScreen(accountsScreen(.loading), named: "light")
    }

    @Test func accountsFailed() {
        assertScreen(accountsScreen(.failed(AppError.serverUnavailable.feedback)), named: "light")
    }

    @Test func accountsEmpty() {
        assertScreen(accountsScreen(.empty), named: "light")
    }

    // MARK: Transactions

    /// A transactions screen with its first page already loaded.
    private func transactionsScreen(_ items: [Core.Transaction]) async -> some View {
        let repository = FakeTransactions(pages: [nil: Page(items: items, nextCursor: nil)])
        let model = TransactionsViewModel(account: Self.accounts[0], repository: repository, calendar: Self.utc)
        await model.loadMore()
        return TransactionsView(model: model)
    }

    private static func transaction(
        _ id: String, _ kind: Core.Transaction.Kind, _ amount: String, _ text: String, daysAgo: Double
    ) -> Core.Transaction {
        Core.Transaction(
            id: id, kind: kind, amount: Decimal(string: amount) ?? 0, currency: "USD", description: text,
            occurredAt: Date(timeIntervalSince1970: 1_769_860_800 - daysAgo * 86_400)
        )
    }

    private static let history = [
        transaction("1", .credit, "2450.00", "Salary", daysAgo: 0),
        transaction("2", .debit, "4.75", "Coffee", daysAgo: 0),
        transaction("3", .debit, "62.30", "Groceries", daysAgo: 1),
        transaction("4", .debit, "120.00", "Transport", daysAgo: 1),
        transaction("5", .debit, "35.00", "Utilities", daysAgo: 3),
    ]

    @Test func transactionsLoaded() async {
        assertScreen(await transactionsScreen(Self.history), named: "light")
        assertScreen(await transactionsScreen(Self.history), dark: true, named: "dark")
        assertScreen(await transactionsScreen(Self.history), largeText: true, named: "large-text")
    }

    @Test func transactionsEmpty() async {
        assertScreen(await transactionsScreen([]), named: "light")
    }
}
