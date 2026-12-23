import DesignSystem
import Foundation
import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import LoginFeature

@Suite struct ATMFilterTests {
    @Test func nearby_keepsWhatIsWithinFiveKilometers_closestFirst() {
        let ids = ATMFilter.nearby.apply(to: ATM.samples.reversed()).map(\.id)

        #expect(ids == ["plaza-central", "parque-norte", "terminal-sur", "mercado-verde"])
    }

    @Test func all_keepsEveryATM() {
        #expect(ATMFilter.all.apply(to: ATM.samples).count == ATM.samples.count)
    }

    @Test func alwaysOpen_keepsOnlyThe24HourATMs_nearAndFar() {
        #expect(
            ATMFilter.alwaysOpen.apply(to: ATM.samples).map(\.id)
                == ["plaza-central", "terminal-sur", "colina-alta"])
    }

    @Test func distance_isInMetersBelowOneKilometer_andFollowsTheLocale() {
        let (near, far) = (ATM.samples[0], ATM.samples[1])

        #expect(near.distanceText(in: Locale(identifier: "en_US")) == "350 m")
        #expect(far.distanceText(in: Locale(identifier: "en_US")) == "1.2 km")
        #expect(far.distanceText(in: Locale(identifier: "es_ES")) == "1,2 km")
    }
}

/// Characterization tests: what the table shows, whatever its data source is made of.
@MainActor
@Suite struct ATMsTableTests {
    private static let english = Locale(identifier: "en_US")

    private func makeTable(_ atms: [ATM] = ATM.samples, locale: Locale = english) -> ATMsTableViewController {
        let controller = ATMsTableViewController()
        controller.view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        controller.show(atms, locale: locale)
        controller.view.layoutIfNeeded()
        return controller
    }

    private func cell(_ row: Int, in controller: ATMsTableViewController) throws -> ATMCell {
        try #require(controller.tableView.cellForRow(at: IndexPath(row: row, section: 0)) as? ATMCell)
    }

    @Test func showsOneRowPerATM_inTheGivenOrder() throws {
        let controller = makeTable(Array(ATM.samples.prefix(3)))

        #expect(controller.tableView.numberOfRows(inSection: 0) == 3)
        #expect(try cell(0, in: controller).nameLabel.text == "Cajero Plaza Central")
        #expect(try cell(2, in: controller).nameLabel.text == "Cajero Terminal Sur")
    }

    @Test func aRow_isReadAsOneElement() throws {
        let controller = makeTable()

        #expect(
            try cell(2, in: controller).accessibilityLabel
                == "Cajero Terminal Sur, Terminal de buses, nivel 1, 2.8 km, Out of service")
    }

    @Test func newATMs_replaceTheRowsAndTheCount() throws {
        let controller = makeTable()
        #expect(controller.header.countLabel.text == "6 ATMS")

        controller.show([ATM.samples[3]], locale: Self.english)
        controller.view.layoutIfNeeded()

        #expect(controller.tableView.numberOfRows(inSection: 0) == 1)
        #expect(try cell(0, in: controller).nameLabel.text == "Cajero Mercado Verde")
        #expect(controller.header.countLabel.text == "1 ATM")
    }

    @Test func anotherLanguage_redrawsTheSameRows() throws {
        let controller = makeTable()

        controller.show(ATM.samples, locale: Locale(identifier: "es_ES"))
        controller.view.layoutIfNeeded()

        #expect(try cell(0, in: controller).stateBadge.text == "Disponible")
        #expect(controller.header.countLabel.text == "6 CAJEROS")
    }

    @Test func anATMThatChangesState_redrawsItsRow() throws {
        let controller = makeTable([ATM.samples[0]])
        let old = ATM.samples[0]
        let closed = ATM(
            id: old.id, name: old.name, address: old.address, distanceInMeters: old.distanceInMeters,
            isAvailable: false, isAlwaysOpen: old.isAlwaysOpen)

        controller.show([closed], locale: Self.english)
        controller.view.layoutIfNeeded()

        #expect(try cell(0, in: controller).stateBadge.text == "Out of service")
    }

    @Test func theTable_isReleasedWithItsScreen() {
        weak var released: ATMsTableViewController?
        autoreleasepool {
            released = makeTable()
        }

        #expect(released == nil)
    }
}

@MainActor
@Suite(.serialized)
struct ATMsSnapshotTests {
    init() {
        DesignSystem.registerFonts()
    }

    @Test(arguments: ["light", "dark", "large-text"])
    func atms(name: String) {
        let style: UIUserInterfaceStyle = name == "dark" ? .dark : .light
        let view = NavigationStack { ATMsView() }
            .environment(\.locale, Locale(identifier: "es_ES"))
            .environment(\.dynamicTypeSize, name == "large-text" ? .accessibility3 : .large)
            .preferredColorScheme(name == "dark" ? .dark : .light)
        assertSnapshot(
            of: view,
            as: .image(
                precision: 0.99, perceptualPrecision: 0.98, layout: .device(config: .iPhone13),
                traits: UITraitCollection(userInterfaceStyle: style)),
            named: name
        )
    }
}
