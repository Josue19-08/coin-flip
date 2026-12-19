import DesignSystem
import SwiftUI

/// "13 · Enviando": covers the tab while the transfer is on its way. The logo's coin flips inside
/// a pulsing ring; the amount and the destination stay on screen so the user knows what is moving.
struct TransferProcessingView: View {
    let amount: String
    let destination: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulsing = false

    var body: some View {
        ZStack {
            Color.hero.ignoresSafeArea()
            VStack(spacing: Spacing.large) {
                Spacer()
                ZStack {
                    Circle()
                        .stroke(Color.accent.opacity(0.35), lineWidth: 2)
                        .frame(width: 180, height: 180)
                        .scaleEffect(pulsing ? 1.15 : 0.85)
                        .opacity(pulsing ? 0 : 1)
                    Circle()
                        .fill(Color.onHero.opacity(0.06))
                        .frame(width: 150, height: 150)
                    CoinFlipLoader(size: 84, foreground: .onHero)
                }
                .frame(height: 200)
                VStack(spacing: Spacing.small) {
                    Text(LocalizedStringResource.transfers("processing.title"))
                        .font(.display(26, relativeTo: .title))
                        .foregroundStyle(Color.onHero)
                        .multilineTextAlignment(.center)
                    Text(LocalizedStringResource.transfers("processing.detail \(amount) \(destination)"))
                        .font(.text(17, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(Color.onHero.opacity(0.75))
                        .multilineTextAlignment(.center)
                }
                Spacer()
                Label {
                    Text(LocalizedStringResource.transfers("processing.secure"))
                } icon: {
                    Image(systemName: "lock.fill")
                }
                .font(.text(13))
                .foregroundStyle(Color.onHero.opacity(0.6))
            }
            .padding(Spacing.large)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeOut(duration: 1.4).repeatForever(autoreverses: false)) { pulsing = true }
        }
    }
}

#Preview("Sending") {
    TransferProcessingView(amount: "$250.00", destination: "Ana Ruiz")
}
