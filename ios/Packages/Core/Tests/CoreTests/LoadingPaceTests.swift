import Testing

@testable import Core

struct LoadingPaceTests {
    private let pace = LoadingPace(minimum: .milliseconds(200))

    @Test func fastWork_isHeldUntilTheMinimum() async throws {
        let elapsed = try await ContinuousClock().measure {
            let value = try await pace.hold { 7 }
            #expect(value == 7)
        }
        #expect(elapsed >= .milliseconds(200))
    }

    @Test func slowWork_waitsNoLonger() async throws {
        let elapsed = try await ContinuousClock().measure {
            try await pace.hold { try await Task.sleep(for: .milliseconds(400)) }
        }
        #expect(elapsed < .milliseconds(550))
    }

    @Test func failure_isAlsoHeld() async {
        let elapsed = await ContinuousClock().measure {
            await #expect(throws: AppError.unexpected) {
                try await pace.hold { () -> Int in throw AppError.unexpected }
            }
        }
        #expect(elapsed >= .milliseconds(200))
    }
}
