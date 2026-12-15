import AppSecurity
import SwiftUI

extension View {
    /// Checks the device once and, if something is wrong, shows a warning the user can dismiss.
    /// The screen behind keeps working: the warning never blocks.
    public func integrityAlert(_ notice: IntegrityNotice) -> some View {
        modifier(IntegrityAlert(notice: notice))
    }
}

private struct IntegrityAlert: ViewModifier {
    let notice: IntegrityNotice

    func body(content: Content) -> some View {
        content
            .alert(
                Text(LocalizedStringResource.login("integrity.title")),
                isPresented: Binding(
                    get: { notice.finding != nil },
                    set: { isPresented in if !isPresented { notice.dismiss() } }
                )
            ) {
                Button(LocalizedStringResource.login("integrity.ok"), role: .cancel) { notice.dismiss() }
            } message: {
                Text(message)
            }
            .task { notice.check() }
    }

    private var message: LocalizedStringResource {
        switch notice.finding {
        case .debugger: .login("integrity.debugger")
        case .jailbreak, nil: .login("integrity.jailbreak")
        }
    }
}
