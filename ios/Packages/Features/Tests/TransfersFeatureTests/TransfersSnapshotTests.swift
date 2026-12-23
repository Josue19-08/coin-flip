import Core
import DesignSystem
import Foundation
import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import TransfersFeature

/// Snapshot tests of the transfer screens (E4-09, ADR-012), including the largest text size.
@MainActor
@Suite(.serialized)
struct TransfersSnapshotTests {
    init() {
        DesignSystem.registerFonts()
    }

    private static let locale = Locale(identifier: "en_US")

    /// A flow with the form filled in: from Everyday to Sam, 50.
    private func filledFlow() async -> TransfersFlow {
        let flow = TransfersFlow(
            accounts: FakeAccounts(), transfers: FakeTransfers(), stepUp: FakeStepUp(), flags: FakeFlags(),
            masker: FakeMasker(),
            onSessionExpired: {}
        )
        await flow.transfer.load()
        flow.transfer.destination = .beneficiary(id: "ben-1")
        flow.transfer.amountText = "50"
        flow.transfer.note = "Dinner"
        return flow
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
        let screen = NavigationStack { view }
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

    @Test func form() async {
        let flow = await filledFlow()
        assertScreen(TransferView(flow: flow, model: flow.transfer), named: "light")
        assertScreen(TransferView(flow: flow, model: flow.transfer), dark: true, named: "dark")
        assertScreen(TransferView(flow: flow, model: flow.transfer), largeText: true, named: "large-text")
    }

    @Test func summary() async {
        let flow = await filledFlow()
        flow.transfer.review(locale: Self.locale)
        assertScreen(TransferSummaryView(flow: flow), named: "light")
        assertScreen(TransferSummaryView(flow: flow), largeText: true, named: "large-text")
    }

    @Test func receipt() async {
        let flow = await filledFlow()
        flow.transfer.review(locale: Self.locale)
        await flow.transfer.confirm(reason: "Send")
        assertScreen(ReceiptView(flow: flow, printsIn: false), named: "light")
        assertScreen(ReceiptView(flow: flow, printsIn: false), dark: true, named: "dark")
    }
}
