import SwiftUI

struct RootView: View {
    let root: CompositionRoot

    var body: some View {
        VStack(spacing: 8) {
            Text("Coin Flip")
                .font(.largeTitle.bold())
            Text("\(root.moduleNames.count) modules wired")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding()
    }
}

#Preview {
    RootView(root: CompositionRoot())
}
