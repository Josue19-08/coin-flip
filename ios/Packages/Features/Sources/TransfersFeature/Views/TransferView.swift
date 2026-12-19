import Core
import DesignSystem
import SwiftUI

/// The Transfer tab: its navigation stack, the form ("11 · Transferir") and the pushed screens.
public struct TransfersTab: View {
    @Bindable private var flow: TransfersFlow
    @Environment(\.locale) private var locale

    public init(flow: TransfersFlow) {
        self.flow = flow
    }

    public var body: some View {
        NavigationStack(path: $flow.path) {
            TransferView(flow: flow, model: flow.transfer)
                .navigationDestination(for: TransfersRoute.self) { route in
                    switch route {
                    case .summary: TransferSummaryView(flow: flow)
                    case .receipt: ReceiptView(flow: flow)
                    case .beneficiaries: BeneficiariesView(flow: flow)
                    case .scheduled: ScheduledTransfersView(model: flow.scheduled)
                    }
                }
        }
        .overlay {
            if flow.showsProcessing, let request = flow.transfer.request {
                TransferProcessingView(
                    amount: request.amount.formatted(
                        .currency(code: flow.transfer.fromAccount?.currency ?? "USD").locale(locale)),
                    destination: flow.transfer.destinationName ?? ""
                )
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: flow.showsProcessing)
        .sheet(isPresented: $flow.isAddingBeneficiary) {
            NewBeneficiarySheet(model: flow.beneficiaries) { flow.isAddingBeneficiary = false }
        }
        .tabItem {
            Label {
                Text(LocalizedStringResource.transfers("transfer.tab"))
            } icon: {
                Image(systemName: "arrow.left.arrow.right")
            }
        }
    }
}

/// "11 · Transferir": from, to, a large amount with quick amounts, a note and, behind the flag,
/// a day to schedule it.
struct TransferView: View {
    let flow: TransfersFlow
    @Bindable var model: TransferModel
    @Environment(\.locale) var locale
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.dynamicTypeSize) var dynamicTypeSize
    @FocusState var amountFocused: Bool
    @FocusState var noteFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                frequentRow
                GroupCard {
                    fromPicker
                    GroupDivider()
                    toPicker
                }
                amountCard
                GroupCard {
                    noteRow
                    if model.canSchedule {
                        GroupDivider()
                        scheduleRow
                        if model.isScheduled {
                            GroupDivider()
                            DatePicker(selection: $model.scheduledDay, in: tomorrow..., displayedComponents: .date) {
                                Text(LocalizedStringResource.transfers("transfer.schedule.day"))
                                    .font(.text(16))
                                    .foregroundStyle(Color.muted)
                            }
                            .padding(.vertical, 12)
                        }
                    }
                }
                if let error = model.formError ?? model.loadError {
                    Text(error.text)
                        .font(.text(14))
                        .foregroundStyle(Color.danger)
                        .padding(.horizontal, Spacing.small)
                }
            }
            .padding(.horizontal, Spacing.medium)
            .padding(.bottom, Spacing.small)
        }
        // Everything fits on one screen, so there is nothing to scroll and no bar to show.
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        // The decimal pad has no return key, so the keyboard gets its own "Done".
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(LocalizedStringResource.transfers("common.done")) {
                    amountFocused = false
                    noteFocused = false
                }
            }
        }
        .background(Color.background.ignoresSafeArea())
        // "Continue" stays above the tab bar, as in the mockup.
        .safeAreaInset(edge: .bottom) {
            Button {
                amountFocused = false
                noteFocused = false
                flow.review(locale: locale)
            } label: {
                Text(LocalizedStringResource.transfers("transfer.continue"))
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.horizontal, Spacing.medium)
            .padding(.vertical, Spacing.small)
            .background(Color.background)
        }
        .navigationTitle(Text(LocalizedStringResource.transfers("transfer.title")))
        .toolbar {
            if model.canSchedule {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        flow.path.append(.scheduled)
                    } label: {
                        Label {
                            Text(LocalizedStringResource.transfers("scheduled.title"))
                        } icon: {
                            Image(systemName: "calendar")
                        }
                    }
                }
            }
        }
        .overlay {
            if model.isLoading, model.accounts.isEmpty { CoinFlipLoader(size: 40) }
        }
        .task {
            if model.accounts.isEmpty { await model.load() }
        }
        .refreshable { await model.load() }
    }

    // MARK: Helpers

    var tomorrow: Date {
        Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date())) ?? Date()
    }

    func money(_ amount: Decimal, _ currency: String, whole: Bool = false) -> String {
        amount.formatted(
            .currency(code: currency).precision(.fractionLength(whole ? 0 : 2)).locale(locale)
        )
    }
}

/// Up to two initials: "Sam Sample" → "SS".
func initials(of name: String) -> String {
    name.split(separator: " ").prefix(2).compactMap(\.first).map { String($0).uppercased() }.joined()
}

func firstWord(of name: String) -> String {
    name.split(separator: " ").first.map(String.init) ?? name
}
