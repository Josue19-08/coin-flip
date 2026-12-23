import DesignSystem
import SwiftUI

/// "ATMs" from the sign-in screen (mockup "Cajeros"): the filter in SwiftUI, the list in UIKit.
struct ATMsView: View {
    var atms = ATM.samples
    @State private var filter = ATMFilter.nearby

    var body: some View {
        VStack(spacing: 0) {
            Picker(selection: $filter) {
                ForEach(ATMFilter.allCases, id: \.self) { filter in
                    Text(filter.title).tag(filter)
                }
            } label: {
                Text(LocalizedStringResource.login("atms.filter"))
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, Spacing.medium)
            .padding(.vertical, Spacing.small)
            ATMsTable(atms: filter.apply(to: atms))
                .ignoresSafeArea(edges: .bottom)
        }
        .background(Color.background.ignoresSafeArea())
        .navigationTitle(Text(LocalizedStringResource.login("atms.title")))
        .navigationBarTitleDisplayMode(.large)
        .toolbar(.visible, for: .navigationBar)
    }
}

/// The UIKit table for SwiftUI screens.
///
/// SwiftUI recreates this struct on every render but keeps the controller: `update` hands it the
/// new values and it decides what to redraw.
struct ATMsTable: UIViewControllerRepresentable {
    let atms: [ATM]

    func makeUIViewController(context: Context) -> ATMsTableViewController {
        ATMsTableViewController()
    }

    func updateUIViewController(_ controller: ATMsTableViewController, context: Context) {
        controller.show(atms, locale: context.environment.locale)
    }
}
