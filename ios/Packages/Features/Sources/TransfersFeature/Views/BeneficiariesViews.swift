import Core
import DesignSystem
import SwiftUI

/// "12 · Beneficiarios": search, saved people (swipe to remove) and "Add beneficiary".
struct BeneficiariesView: View {
    let flow: TransfersFlow
    @State private var query = ""

    private var model: BeneficiariesModel { flow.beneficiaries }

    var body: some View {
        List {
            switch model.state {
            case .idle, .loading:
                CoinFlipLoader(size: 32).frame(maxWidth: .infinity).listRowBackground(Color.clear)
            case .empty:
                Text(LocalizedStringResource.transfers("beneficiaries.empty"))
                    .font(.text(15))
                    .foregroundStyle(Color.muted)
                    .listRowBackground(Color.surface)
            case .failed(let message):
                Text(message.text)
                    .font(.text(15))
                    .foregroundStyle(Color.danger)
                    .listRowBackground(Color.surface)
            case .loaded(let list):
                people(BeneficiariesModel.matching(query, in: list))
            }
        }
        .contentMargins(.horizontal, Spacing.medium, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .background(Color.background.ignoresSafeArea())
        .searchable(
            text: $query, placement: .navigationBarDrawer(displayMode: .always),
            prompt: Text(LocalizedStringResource.transfers("beneficiaries.search"))
        )
        .safeAreaInset(edge: .bottom) {
            Button(action: add) {
                Label {
                    Text(LocalizedStringResource.transfers("beneficiaries.add"))
                } icon: {
                    Image(systemName: "plus")
                }
            }
            .buttonStyle(SecondaryButtonStyle())
            .padding(Spacing.medium)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: add) { Image(systemName: "plus") }
                    .tint(Color.ink)
                    .accessibilityLabel(Text(LocalizedStringResource.transfers("beneficiaries.add")))
            }
        }
        .navigationTitle(Text(LocalizedStringResource.transfers("beneficiaries.title")))
        .task { await model.load() }
        .refreshable { await model.load() }
    }

    private func add() {
        flow.isAddingBeneficiary = true
    }

    @ViewBuilder private func people(_ list: [Beneficiary]) -> some View {
        if list.isEmpty {
            ContentUnavailableView.search(text: query).listRowBackground(Color.clear)
        } else {
            Section {
                ForEach(Array(list.enumerated()), id: \.element.id) { index, beneficiary in
                    row(beneficiary, isFirst: index == 0)
                        .listRowBackground(Color.surface)
                        .listRowSeparatorTint(Color.line)
                        .swipeActions {
                            Button(role: .destructive) {
                                Task { await model.remove(beneficiary) }
                            } label: {
                                Text(LocalizedStringResource.transfers("beneficiaries.remove"))
                            }
                        }
                }
            } header: {
                Text(LocalizedStringResource.transfers("beneficiaries.count \(list.count)"))
                    .textCase(.uppercase)
                    .font(.text(13, weight: .bold))
                    .foregroundStyle(Color.muted)
            } footer: {
                Text(LocalizedStringResource.transfers("beneficiaries.swipe-hint"))
                    .font(.text(13))
                    .foregroundStyle(Color.muted)
            }
        }
    }

    /// The first one carries the brand's dark circle, as in the mockup; the rest stay light.
    private func row(_ beneficiary: Beneficiary, isFirst: Bool) -> some View {
        HStack(spacing: 12) {
            Text(verbatim: initials(of: beneficiary.name))
                .font(.text(14, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .padding(Spacing.extraSmall)
                .foregroundStyle(isFirst ? Color.accent : Color.ink)
                .frame(width: 44, height: 44)
                .background(isFirst ? Color.hero : Color.soft, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: beneficiary.name)
                    .font(.text(16, weight: .semibold))
                    .foregroundStyle(Color.ink)
                Text(verbatim: flow.masker.maskedAccountNumber(beneficiary.accountNumber))
                    .font(.text(13))
                    .monospacedDigit()
                    .foregroundStyle(Color.muted)
            }
        }
        .padding(.vertical, Spacing.extraSmall)
        .accessibilityElement(children: .combine)
    }
}

/// "13 · Nuevo beneficiario": name and account number; Save asks for Face ID first.
struct NewBeneficiarySheet: View {
    @Bindable var model: BeneficiariesModel
    let close: () -> Void
    @FocusState private var field: Field?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private enum Field { case name, account }

    /// The label on the left and what is typed beside it, as the mockup; stacked when it is too wide.
    private func field(
        _ title: String.LocalizationValue, placeholder: String.LocalizationValue, text: Binding<String>
    ) -> some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        let layout =
            isLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.extraSmall))
            : AnyLayout(HStackLayout(spacing: Spacing.medium))
        return layout {
            Text(LocalizedStringResource.transfers(title))
                .foregroundStyle(Color.muted)
                .frame(width: isLarge ? nil : 80, alignment: .leading)
                .accessibilityHidden(true)
            TextField(text: text) {
                Text(LocalizedStringResource.transfers(placeholder))
            }
            .foregroundStyle(Color.ink)
            .accessibilityLabel(Text(LocalizedStringResource.transfers(title)))
        }
        .font(.text(17))
        .frame(minHeight: TouchTarget.minimum)
        .listRowBackground(Color.surface)
        .listRowSeparatorTint(Color.line)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    field("beneficiary.name", placeholder: "beneficiary.name", text: $model.newName)
                        .textContentType(.name)
                        .focused($field, equals: .name)
                        .submitLabel(.next)
                        .onSubmit { field = .account }
                    field(
                        "beneficiary.account", placeholder: "beneficiary.account.format", text: $model.newAccountNumber
                    )
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .monospacedDigit()
                    .focused($field, equals: .account)
                    // The last field: the keyboard closes so Save is in reach.
                    .submitLabel(.done)
                    .onSubmit { field = nil }
                } footer: {
                    VStack(alignment: .leading, spacing: Spacing.small) {
                        Text(LocalizedStringResource.transfers("beneficiary.face-id-note"))
                            .foregroundStyle(Color.muted)
                        if let error = model.saveError {
                            Text(error.text).foregroundStyle(Color.danger)
                        }
                    }
                    .font(.text(13))
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.background.ignoresSafeArea())
            .navigationTitle(Text(LocalizedStringResource.transfers("beneficiary.new")))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(LocalizedStringResource.transfers("beneficiary.new"))
                        .font(.text(17, weight: .semibold))
                        .foregroundStyle(Color.ink)
                        .accessibilityAddTraits(.isHeader)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button(LocalizedStringResource.transfers("common.cancel")) {
                        model.cancelNew()
                        close()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if model.isSaving {
                        CoinFlipLoader(size: 22)
                    } else {
                        Button(LocalizedStringResource.transfers("common.save")) {
                            Task {
                                let reason = String(localized: LocalizedStringResource.transfers("beneficiary.reason"))
                                if await model.save(reason: reason) { close() }
                            }
                        }
                        .disabled(!model.canSave)
                    }
                }
            }
        }
    }
}

/// "15 · Programadas": future transfers, earliest first. Only reachable while the flag is on.
struct ScheduledTransfersView: View {
    let model: ScheduledTransfersModel
    @Environment(\.locale) private var locale

    var body: some View {
        List {
            switch model.state {
            case .idle, .loading:
                CoinFlipLoader(size: 32).frame(maxWidth: .infinity).listRowBackground(Color.clear)
            case .empty:
                Text(LocalizedStringResource.transfers("scheduled.empty")).foregroundStyle(Color.muted)
            case .failed(let message):
                Text(message.text).foregroundStyle(Color.danger)
            case .loaded(let list):
                Section {
                    ForEach(list) { item in
                        HStack(spacing: 12) {
                            Image(systemName: "calendar")
                                .frame(width: 40, height: 40)
                                .background(Color.soft, in: RoundedRectangle(cornerRadius: 12))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: item.toName).font(.text(15, weight: .semibold))
                                Text(
                                    item.executeOn.formatted(
                                        Date.FormatStyle(
                                            date: .abbreviated, time: .omitted, locale: locale, timeZone: .gmt)
                                    )
                                )
                                .font(.text(13))
                                .foregroundStyle(Color.muted)
                            }
                            Spacer()
                            Text(item.amount.formatted(.currency(code: item.currency).locale(locale)))
                                .font(.text(15, weight: .bold))
                                .monospacedDigit()
                        }
                        .accessibilityElement(children: .combine)
                        .listRowBackground(Color.surface)
                    }
                } footer: {
                    Text(LocalizedStringResource.transfers("scheduled.footnote"))
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.background.ignoresSafeArea())
        .navigationTitle(Text(LocalizedStringResource.transfers("scheduled.title")))
        .task { await model.load() }
        .refreshable { await model.load() }
    }
}
