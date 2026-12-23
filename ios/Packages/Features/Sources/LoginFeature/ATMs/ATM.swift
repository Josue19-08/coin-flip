import Foundation

/// One ATM of the list (RF-15). Names, addresses and distances are fictional.
struct ATM: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let address: String
    let distanceInMeters: Double
    let isAvailable: Bool
    let isAlwaysOpen: Bool

    /// "350 m" or "1.2 km", with the decimal separator of `locale`.
    func distanceText(in locale: Locale) -> String {
        let meters = Measurement(value: distanceInMeters, unit: UnitLength.meters)
        let isShort = distanceInMeters < 1000
        return (isShort ? meters : meters.converted(to: .kilometers)).formatted(
            .measurement(
                width: .abbreviated, usage: .asProvided,
                numberFormatStyle: .number.precision(.fractionLength(isShort ? 0 : 1))
            )
            .locale(locale)
        )
    }
}

extension ATM {
    static let samples: [ATM] = [
        ATM(
            id: "plaza-central", name: "Cajero Plaza Central", address: "Av. Central 120",
            distanceInMeters: 350, isAvailable: true, isAlwaysOpen: true),
        ATM(
            id: "parque-norte", name: "Cajero Parque Norte", address: "Calle 14 #55",
            distanceInMeters: 1200, isAvailable: true, isAlwaysOpen: false),
        ATM(
            id: "terminal-sur", name: "Cajero Terminal Sur", address: "Terminal de buses, nivel 1",
            distanceInMeters: 2800, isAvailable: false, isAlwaysOpen: true),
        ATM(
            id: "mercado-verde", name: "Cajero Mercado Verde", address: "Av. Los Cedros 301",
            distanceInMeters: 3400, isAvailable: true, isAlwaysOpen: false),
        ATM(
            id: "colina-alta", name: "Cajero Colina Alta", address: "Calle 80 #12",
            distanceInMeters: 7600, isAvailable: true, isAlwaysOpen: true),
        ATM(
            id: "muelle-azul", name: "Cajero Muelle Azul", address: "Paseo del Muelle 9",
            distanceInMeters: 12_300, isAvailable: true, isAlwaysOpen: false),
    ]
}

/// The choices above the list.
enum ATMFilter: CaseIterable, Hashable, Sendable {
    case nearby
    case all
    case alwaysOpen

    /// "Near me" shows what is within this distance.
    static let nearbyLimitInMeters: Double = 5000

    var title: LocalizedStringResource {
        switch self {
        case .nearby: .login("atms.filter.nearby")
        case .all: .login("atms.filter.all")
        case .alwaysOpen: .login("atms.filter.always-open")
        }
    }

    /// The ATMs this filter lets through, closest first.
    func apply(to atms: [ATM]) -> [ATM] {
        atms.filter(includes).sorted { $0.distanceInMeters < $1.distanceInMeters }
    }

    private func includes(_ atm: ATM) -> Bool {
        switch self {
        case .nearby: atm.distanceInMeters <= Self.nearbyLimitInMeters
        case .all: true
        case .alwaysOpen: atm.isAlwaysOpen
        }
    }
}
