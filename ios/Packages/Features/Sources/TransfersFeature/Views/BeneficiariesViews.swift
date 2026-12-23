import Core
import DesignSystem
import SwiftUI

/// "12 · Beneficiarios": saved people, swipe to remove, and "Add beneficiary".
struct BeneficiariesView: View {
    let flow: TransfersFlow

    private var model: BeneficiariesModel { flow.beneficiaries }

    var body: some View {
        List {
            switch model.state {
            case .idle, .loading:
                CoinFlipLoader(size: 32).frame(maxWidth: .infinity).listRowBackground(Color.clear)
            case .empty:
                Text(LocalizedStringResource.transfers("beneficiaries.empty")).foregroundStyle(Color.muted)
            case .failed(let message):
                Text(message.text).foregroundStyle(Color.danger)
            case .loaded(let list):
                Section {
                    ForEach(list) { beneficiary in
                        row(beneficiary)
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
                } footer: {
                    Text(LocalizedStringResource.transfers("beneficiaries.swipe-hint"))
                }
            }
            Section {
                Button {
                    flow.isAddingBeneficiary = true
                } label: {
                    Label {
                        Text(LocalizedStringResource.transfers("beneficiaries.add"))
                    } icon: {
                        Image(systemName: "person.badge.plus")
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.background.ignoresSafeArea())
        .navigationTitle(Text(LocalizedStringResource.transfers("beneficiaries.title")))
        .task { await model.load() }
        .refreshable { await model.load() }
    }

    @ViewBuilder private func row(_ beneficiary: Beneficiary) -> some View {
        HStack(spacing: 12) {
            Text(verbatim: initials(of: beneficiary.name))
                .font(.text(14, weight: .bold))
                .foregroundStyle(Color.onHero)
                .frame(width: 40, height: 40)
                .background(Color.hero, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: beneficiary.name).font(.text(15, weight: .semibold))
                Text(verbatim: flow.masker.maskedAccountNumber(beneficiary.accountNumber))
                    .font(.text(13))
                    .foregroundStyle(Color.muted)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// "13 · Nuevo beneficiario": name and account number; Save asks for Face ID first.
struct NewBeneficiarySheet: View {
    @Bindable var model: BeneficiariesModel
    let close: () -> Void
    @FocusState private var field: Field?

    private enum Field { case name, account }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(text: $model.newName) {
                        Text(LocalizedStringResource.transfers("beneficiary.name"))
                    }
                    .textContentType(.name)
                    .focused($field, equals: .name)
                    .submitLabel(.next)
                    .onSubmit { field = .account }
                    TextField(text: $model.newAccountNumber) {
                        Text(LocalizedStringResource.transfers("beneficiary.account"))
                    }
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
                        if let error = model.saveError {
                            Text(error.text).foregroundStyle(Color.danger)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.background.ignoresSafeArea())
            .navigationTitle(Text(LocalizedStringResource.transfers("beneficiary.new")))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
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
