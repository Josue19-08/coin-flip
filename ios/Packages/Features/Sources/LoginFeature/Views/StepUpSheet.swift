import AppSecurity
import Core
import DesignSystem
import SwiftUI

extension View {
    /// Shows the PIN sheet whenever a step-up confirmation needs the PIN (ADR-002: modal steps are
    /// sheets driven from the root). Closing the sheet cancels the confirmation.
    public func stepUpHost(_ controller: StepUpController) -> some View {
        sheet(
            item: Binding(
                get: { controller.pinRequest },
                set: { request in if request == nil { controller.cancelPin() } }
            )
        ) { request in
            NavigationStack {
                StepUpPinSheet(controller: controller, request: request)
            }
        }
    }
}

/// "Confirm with your PIN" for a sensitive action, after Face ID did not get in.
private struct StepUpPinSheet: View {
    let controller: StepUpController
    let request: StepUpPinRequest
    @State private var input = PinInput(length: PinStore.length)
    @State private var isChecking = false

    var body: some View {
        PinLayout(
            title: .login("stepup.title"),
            subtitle: Text(verbatim: request.reason),
            input: input,
            error: request.attemptsLeft.map { FeedbackMessage(kind: .error, text: .login("pin.error.wrong \($0)")) },
            isBusy: isChecking,
            onKey: press,
            footer: { EmptyView() }
        )
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(LocalizedStringResource.login("pin.cancel")) { controller.cancelPin() }
            }
        }
    }

    private func press(_ key: PinKey) {
        guard !isChecking, input.apply(key) else { return }
        let pin = input.value
        input.clear()
        isChecking = true
        Task {
            await controller.submitPin(pin)
            isChecking = false
        }
    }
}
