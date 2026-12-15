import Testing
import UIKit

@testable import DesignSystem

struct PinInputTests {
    @Test func digitsFillUpToTheLengthAndThenStop() {
        var input = PinInput(length: 4)

        let completions = [1, 2, 3, 4, 5].map { input.apply(.digit($0)) }

        #expect(completions == [false, false, false, true, false])
        #expect(input.value == "1234")
        #expect(input.isComplete)
    }

    @Test func deleteRemovesTheLastDigitAndIgnoresAnEmptyInput() {
        var input = PinInput(length: 4)
        input.apply(.delete)
        input.apply(.digit(7))
        input.apply(.digit(8))

        input.apply(.delete)

        #expect(input.value == "7")
    }

    @Test func otherKeysDoNotType() {
        var input = PinInput(length: 4)

        input.apply(.biometrics)
        input.apply(.digit(10))
        input.apply(.digit(-1))

        #expect(input.value.isEmpty)
    }

    @Test func printingOrDumpingNeverShowsTheDigits() {
        var input = PinInput(length: 4)
        for digit in [9, 3, 1] { input.apply(.digit(digit)) }
        var dumped = ""
        dump(input, to: &dumped)

        for text in [String(describing: input), String(reflecting: input), "\(input)", dumped] {
            #expect(!text.contains("931"), "PIN leaked in: \(text)")
            #expect(!text.contains("9"), "Digit leaked in: \(text)")
        }
    }
}

@MainActor
struct PinKeypadViewTests {
    private final class Recorder: PinKeypadViewDelegate {
        var keys: [PinKey] = []
        func keypad(_ keypad: PinKeypadView, didTap key: PinKey) { keys.append(key) }
    }

    /// Keys in reading order: 1–9, biometrics, 0, delete.
    private func keys(of keypad: PinKeypadView) -> [UIButton] {
        func buttons(in view: UIView) -> [UIButton] {
            view.subviews.flatMap { ($0 as? UIButton).map { [$0] } ?? buttons(in: $0) }
        }
        return buttons(in: keypad)
    }

    @Test func hasTwelveSlotsThatVoiceOverReadsAsKeys() {
        let keypad = PinKeypadView()
        let all = keys(of: keypad)

        #expect(all.count == 12)
        let digits = all.enumerated().filter { $0.offset != 9 && $0.offset != 11 }.map(\.element)
        #expect(digits.map(\.accessibilityLabel) == ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"])
        #expect(all[11].accessibilityLabel?.isEmpty == false)
        #expect(all.allSatisfy { $0.accessibilityTraits.contains(.keyboardKey) })
    }

    @Test func tappingKeysTellsTheDelegate() {
        let keypad = PinKeypadView()
        let recorder = Recorder()
        keypad.delegate = recorder
        keypad.biometricSymbol = "faceid"
        let all = keys(of: keypad)

        for index in [0, 10, 11, 9] { all[index].sendActions(for: .touchUpInside) }

        #expect(recorder.keys == [.digit(1), .digit(0), .delete, .biometrics])
    }

    @Test func withoutBiometricsTheSlotIsEmptyAndSilent() {
        let keypad = PinKeypadView()
        let slot = keys(of: keypad)[9]

        #expect(slot.alpha == 0)
        #expect(!slot.isAccessibilityElement)
        #expect(!slot.isUserInteractionEnabled)

        keypad.biometricSymbol = "faceid"
        keypad.biometricLabel = "Use Face ID"

        #expect(slot.alpha == 1)
        #expect(slot.isAccessibilityElement)
        #expect(slot.accessibilityLabel == "Use Face ID")
    }

    @Test func theCoordinatorForwardsToTheLatestClosure() {
        var received: [String] = []
        let coordinator = PinKeypad { _ in received.append("old") }.makeCoordinator()
        coordinator.onKey = { _ in received.append("new") }

        coordinator.keypad(PinKeypadView(), didTap: .digit(5))

        #expect(received == ["new"])
    }
}
