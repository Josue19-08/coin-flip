import SwiftUI
import UIKit

/// The UIKit `PinKeypadView` for SwiftUI screens.
///
/// SwiftUI recreates this struct on every render, so the keypad's delegate is the `Coordinator`,
/// which lives as long as the keypad and forwards each key to the latest `onKey`.
public struct PinKeypad: UIViewRepresentable {
    private let biometricSymbol: String?
    private let biometricLabel: String?
    private let onKey: (PinKey) -> Void

    /// `biometricSymbol` and `biometricLabel` describe the bottom-left key; `nil` leaves it empty.
    public init(
        biometricSymbol: String? = nil,
        biometricLabel: String? = nil,
        onKey: @escaping (PinKey) -> Void
    ) {
        self.biometricSymbol = biometricSymbol
        self.biometricLabel = biometricLabel
        self.onKey = onKey
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(onKey: onKey)
    }

    public func makeUIView(context: Context) -> PinKeypadView {
        let keypad = PinKeypadView()
        keypad.delegate = context.coordinator
        return keypad
    }

    public func updateUIView(_ keypad: PinKeypadView, context: Context) {
        // Update the existing keypad; never create a new one here.
        context.coordinator.onKey = onKey
        keypad.biometricSymbol = biometricSymbol
        keypad.biometricLabel = biometricLabel
    }

    public func sizeThatFits(_ proposal: ProposedViewSize, uiView: PinKeypadView, context: Context) -> CGSize? {
        uiView.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
    }

    public final class Coordinator: PinKeypadViewDelegate {
        var onKey: (PinKey) -> Void

        init(onKey: @escaping (PinKey) -> Void) {
            self.onKey = onKey
        }

        public func keypad(_ keypad: PinKeypadView, didTap key: PinKey) {
            onKey(key)
        }
    }
}

/// The row of dots above the keypad: filled for each digit typed.
///
/// VoiceOver hears how many digits are in ("2 of 4 digits entered"), never which ones.
public struct PinDots: View {
    private let count: Int
    private let length: Int
    private let isError: Bool

    public init(count: Int, length: Int, isError: Bool = false) {
        self.count = count
        self.length = length
        self.isError = isError
    }

    public var body: some View {
        HStack(spacing: 18) {
            ForEach(0..<length, id: \.self) { index in
                Circle()
                    .fill(index < count ? dotColor : .clear)
                    .strokeBorder(index < count ? .clear : Color.muted, lineWidth: 2)
                    .frame(width: 16, height: 16)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("pin.progress \(count) \(length)", bundle: .module))
    }

    private var dotColor: Color { isError ? .danger : .ink }
}

#Preview("PIN keypad") {
    @Previewable @State var input = PinInput(length: 4)
    VStack(spacing: 30) {
        PinDots(count: input.count, length: input.length)
        PinKeypad(biometricSymbol: "faceid", biometricLabel: "Use Face ID") { key in
            input.apply(key)
        }
    }
    .padding()
}
