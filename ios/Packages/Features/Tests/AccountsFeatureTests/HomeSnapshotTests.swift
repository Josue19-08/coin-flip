import Core
import DesignSystem
import Foundation
import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import AccountsFeature

/// Snapshot tests of the home tab, including the largest text size.
@MainActor
@Suite(.serialized)
struct HomeSnapshotTests {
    init() {
        DesignSystem.registerFonts()
    }

    private static let locale = Locale(identifier: "en_US")

    private static let accounts = [
        Account(
            id: "a", name: "Everyday", number: "CF000000004821", balance: Decimal(string: "8240.17") ?? 0,
            currency: "USD"),
        Account(id: "b", name: "Savings", number: "CF000000009034", balance: 15_600, currency: "USD"),
    ]

    private static func transaction(
        _ id: String, _ kind: Core.Transaction.Kind, _ amount: String, _ text: String, daysAgo: Double
    ) -> Core.Transaction {
        Core.Transaction(
            id: id, kind: kind, amount: Decimal(string: amount) ?? 0, currency: "USD", description: text,
            occurredAt: Date(timeIntervalSince1970: 1_769_860_800 - daysAgo * 86_400))
    }

    private static let recent = [
        transaction("1", .credit, "2450.00", "Salary", daysAgo: 30),
        transaction("2", .debit, "4.75", "Coffee", daysAgo: 31),
    ]

    private func home(_ state: ViewState<AccountsSummary>) -> HomeView {
        HomeView(
            model: AccountsViewModel(state: state), recent: RecentActivityModel(items: Self.recent),
            greetingName: "Daniela", actions: HomeActions(transfer: {}, accounts: {}, history: {}))
    }

    private func assertScreen(
        _ state: ViewState<AccountsSummary>,
        dark: Bool = false,
        largeText: Bool = false,
        named name: String,
        fileID: StaticString = #fileID,
        file: StaticString = #filePath,
        testName: String = #function,
        line: UInt = #line,
        column: UInt = #column
    ) {
        let screen = home(state)
            .environment(\.locale, Self.locale)
            .environment(\.timeZone, TimeZone(identifier: "UTC") ?? .gmt)
            .environment(\.dynamicTypeSize, largeText ? .accessibility3 : .large)
            .preferredColorScheme(dark ? .dark : .light)
        assertSnapshot(
            of: screen,
            as: .image(
                precision: 0.99,
                perceptualPrecision: 0.98,
                layout: .device(config: .iPhone13),
                traits: UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
            ),
            named: name,
            fileID: fileID, file: file, testName: testName, line: line, column: column
        )
    }

    @Test func homeLoaded() {
        let state = ViewState.loaded(AccountsSummary(accounts: Self.accounts))
        assertScreen(state, named: "light")
        assertScreen(state, dark: true, named: "dark")
        assertScreen(state, largeText: true, named: "large-text")
    }

    @Test func homeLoading() {
        assertScreen(.loading, named: "light")
    }
}
