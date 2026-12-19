import Foundation
import Testing

@testable import DesignSystem

struct CoinFlipLoaderTests {
    @Test func theCoin_keepsTurning_asTimePasses() {
        let start = Date(timeIntervalSinceReferenceDate: 1000)
        let later = start.addingTimeInterval(0.3)

        #expect(CoinFlipLoader.turns(at: start, since: start) == 0)
        #expect(CoinFlipLoader.turns(at: later, since: start) > 0)
    }

    @Test(arguments: [0.0, 0.1, 0.45, 0.89, 12.345, 98_765.4321])
    func theTurn_alwaysStaysWithinOneFlip(seconds: Double) {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let turns = CoinFlipLoader.turns(at: Date(timeIntervalSinceReferenceDate: seconds), since: start)

        #expect(turns >= 0)
        #expect(turns < 1)
    }
}
