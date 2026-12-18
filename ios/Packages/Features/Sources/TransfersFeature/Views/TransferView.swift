import Core
import DesignSystem
import SwiftUI

/// The Transfer tab: its navigation stack, the form ("11 · Transferir") and the pushed screens.
public struct TransfersTab: View {
    @Bindable private var flow: TransfersFlow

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
    @Environment(\.locale) private var locale
    @FocusState private var amountFocused: Bool

    var body: some View {
        Form {
            Section {
                frequentRow
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            Section {
                fromPicker
                toPicker
            }
            Section {
                amountField
                quickAmounts
            } footer: {
                if let from = model.fromAccount {
                    Text(LocalizedStringResource.transfers("transfer.available \(money(from.balance, from.currency))"))
                }
            }
            Section {
                TextField(text: $model.note) {
                    Text(LocalizedStringResource.transfers("transfer.note"))
                }
                if model.canSchedule {
                    Toggle(isOn: $model.isScheduled) {
                        Text(LocalizedStringResource.transfers("transfer.schedule"))
                    }
                    if model.isScheduled {
                        DatePicker(
                            selection: $model.scheduledDay,
                            in: tomorrow...,
                            displayedComponents: .date
                        ) {
                            Text(LocalizedStringResource.transfers("transfer.schedule.day"))
                        }
                    }
                }
            }
            Section {
                if let error = model.formError ?? model.loadError {
                    Text(error.text).foregroundStyle(Color.danger)
                }
                Button {
                    amountFocused = false
                    flow.review(locale: locale)
                } label: {
                    Text(LocalizedStringResource.transfers("transfer.continue"))
                }
                .buttonStyle(PrimaryButtonStyle())
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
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

    // MARK: Pieces

    /// "New", the saved beneficiaries as initials and "My accounts", like the mockup's frequent row.
    @ViewBuilder private var frequentRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: Spacing.medium) {
                circle(systemImage: "plus", title: .transfers("transfer.new")) {
                    flow.path.append(.beneficiaries)
                }
                ForEach(model.beneficiaries) { beneficiary in
                    circle(
                        initials: initials(of: beneficiary.name),
                        title: LocalizedStringResource(stringLiteral: firstWord(of: beneficiary.name)),
                        isOn: model.destination == .beneficiary(id: beneficiary.id)
                    ) {
                        model.destination = .beneficiary(id: beneficiary.id)
                    }
                }
            }
            .padding(.vertical, Spacing.small)
        }
    }

    @ViewBuilder
    private func circle(
        systemImage: String? = nil,
        initials: String? = nil,
        title: LocalizedStringResource,
        isOn: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Group {
                    if let systemImage {
                        Image(systemName: systemImage).font(.system(size: 18, weight: .semibold))
                    } else {
                        Text(verbatim: initials ?? "").font(.text(16, weight: .bold))
                    }
                }
                .foregroundStyle(isOn ? Color.onAccent : Color.ink)
                // The circle keeps its size, so its content stops growing before it overflows.
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .frame(width: 52, height: 52)
                .background(isOn ? Color.accent : Color.surface, in: Circle())
                Text(title)
                    .font(.text(12, weight: .medium))
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
            }
            .frame(width: 64)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    @ViewBuilder private var fromPicker: some View {
        Picker(selection: $model.fromAccountID) {
            ForEach(model.accounts) { account in
                Text(verbatim: "\(account.name) · \(money(account.balance, account.currency))")
                    .tag(Optional(account.id))
            }
        } label: {
            Text(LocalizedStringResource.transfers("transfer.from"))
        }
    }

    @ViewBuilder private var toPicker: some View {
        Picker(selection: $model.destination) {
            Text(LocalizedStringResource.transfers("transfer.to.choose")).tag(TransferDestination?.none)
            ForEach(model.otherAccounts) { account in
                Text(verbatim: account.name).tag(Optional(TransferDestination.ownAccount(id: account.id)))
            }
            ForEach(model.beneficiaries) { beneficiary in
                Text(verbatim: "\(beneficiary.name) •••• \(beneficiary.accountNumber.suffix(4))")
                    .tag(Optional(TransferDestination.beneficiary(id: beneficiary.id)))
            }
        } label: {
            Text(LocalizedStringResource.transfers("transfer.to"))
        }
    }

    @ViewBuilder private var amountField: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(LocalizedStringResource.transfers("transfer.amount"))
                .font(.text(13))
                .foregroundStyle(Color.muted)
            TextField(text: $model.amountText) {
                Text(verbatim: "0")
            }
            .font(.display(40, relativeTo: .largeTitle))
            .keyboardType(.decimalPad)
            .focused($amountFocused)
            .monospacedDigit()
        }
        .padding(.vertical, Spacing.small)
    }

    @ViewBuilder private var quickAmounts: some View {
        // Four in a row; with large text they wrap onto more rows instead of being cut.
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: Spacing.small)], spacing: Spacing.small) {
            ForEach(TransferModel.quickAmounts, id: \.self) { amount in
                Button {
                    model.setAmount(amount, locale: locale)
                } label: {
                    Text(money(amount, model.fromAccount?.currency ?? "USD", whole: true))
                        .font(.text(14, weight: .semibold))
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(Color.soft, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: Helpers

    private var tomorrow: Date {
        Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date())) ?? Date()
    }

    private func money(_ amount: Decimal, _ currency: String, whole: Bool = false) -> String {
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
