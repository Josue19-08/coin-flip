import Core
import DesignSystem
import SwiftUI

/// The rows and cards of the transfer form, laid out as mockup 11.
extension TransferView {
    /// "New", the saved beneficiaries as initials and "My accounts", like the mockup's frequent row.
    @ViewBuilder var frequentRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: Spacing.small + 4) {
                circle(systemImage: "plus", title: .transfers("transfer.new"), outlined: true) {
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
                if let own = model.otherAccounts.first {
                    circle(
                        systemImage: "arrow.left.arrow.right",
                        title: .transfers("transfer.my-accounts"),
                        isOn: model.destination == .ownAccount(id: own.id),
                        tinted: true
                    ) {
                        model.destination = .ownAccount(id: own.id)
                    }
                }
            }
            .padding(.vertical, Spacing.small)
        }
        .scrollClipDisabled()
    }

    @ViewBuilder
    func circle(
        systemImage: String? = nil,
        initials: String? = nil,
        title: LocalizedStringResource,
        isOn: Bool = false,
        outlined: Bool = false,
        tinted: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Group {
                    if let systemImage {
                        Image(systemName: systemImage).font(.system(size: 20, weight: .semibold))
                    } else {
                        Text(verbatim: initials ?? "").font(.text(17, weight: .bold))
                    }
                }
                // Selected: dark with lime in light mode; light with dark text in dark mode.
                .foregroundStyle(isOn ? (colorScheme == .dark ? Color.background : Color.accent) : Color.ink)
                // The circle keeps its size, so its content stops growing before it overflows.
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .frame(width: 52, height: 52)
                .background {
                    if isOn {
                        Circle().fill(Color.ink)
                    } else if outlined {
                        FilledBorder(Circle(), fill: Color.background, border: Color.muted.opacity(0.6))
                    } else {
                        Circle().fill(tinted ? Color.accent.opacity(0.35) : Color.soft)
                    }
                }
                Text(title)
                    .font(.text(13, weight: isOn ? .semibold : .regular))
                    .foregroundStyle(isOn ? Color.ink : Color.muted)
                    .multilineTextAlignment(.center)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                    .minimumScaleFactor(0.75)
            }
            .frame(width: dynamicTypeSize.isAccessibilitySize ? 132 : 72)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// One "From"/"To" row: a menu that looks like the mockup's row with up-down arrows.
    func pickerRow(
        _ title: LocalizedStringResource, value: String, detail: String?, @ViewBuilder menu: () -> some View
    ) -> some View {
        Menu {
            menu()
        } label: {
            // With accessibility text sizes the row stacks, so labels never break mid-word.
            let layout =
                dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(spacing: Spacing.small + 4))
            layout {
                Text(title)
                    .font(.text(16))
                    .foregroundStyle(Color.muted)
                    .frame(minWidth: dynamicTypeSize.isAccessibilitySize ? nil : 64, alignment: .leading)
                Text(verbatim: value)
                    .font(.text(17, weight: .semibold))
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                Spacer(minLength: Spacing.small)
                if let detail {
                    Text(verbatim: detail)
                        .font(.text(15))
                        .foregroundStyle(Color.muted)
                        .monospacedDigit()
                        .lineLimit(1)
                }
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.muted)
            }
            .padding(.vertical, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder var fromPicker: some View {
        let from = model.fromAccount
        pickerRow(
            .transfers("transfer.from"),
            value: from?.name ?? "—",
            detail: from.map { money($0.balance, $0.currency) }
        ) {
            Picker(selection: $model.fromAccountID) {
                ForEach(model.accounts) { account in
                    Text(verbatim: "\(account.name) · \(money(account.balance, account.currency))")
                        .tag(Optional(account.id))
                }
            } label: {
                EmptyView()
            }
        }
    }

    @ViewBuilder var toPicker: some View {
        pickerRow(
            .transfers("transfer.to"),
            value: model.destinationName ?? LocalizedStringResource.transfers("transfer.to.choose").string(in: locale),
            detail: destinationDetail
        ) {
            Picker(selection: $model.destination) {
                ForEach(model.otherAccounts) { account in
                    Text(verbatim: account.name).tag(Optional(TransferDestination.ownAccount(id: account.id)))
                }
                ForEach(model.beneficiaries) { beneficiary in
                    Text(verbatim: "\(beneficiary.name) \(flow.masker.maskedAccountNumber(beneficiary.accountNumber))")
                        .tag(Optional(TransferDestination.beneficiary(id: beneficiary.id)))
                }
            } label: {
                EmptyView()
            }
        }
    }

    var destinationDetail: String? {
        switch model.destination {
        case .beneficiary(let id):
            model.beneficiaries.first { $0.id == id }.map { flow.masker.maskedAccountNumber($0.accountNumber) }
        case .ownAccount(let id):
            model.accounts.first { $0.id == id }.map { flow.masker.maskedAccountNumber($0.number) }
        case nil:
            nil
        }
    }

    /// The large centred amount, what is available and the quick amounts.
    var amountCard: some View {
        VStack(spacing: Spacing.small) {
            Text(LocalizedStringResource.transfers("transfer.amount"))
                .textCase(.uppercase)
                .font(.text(13, weight: .bold))
                .tracking(0.6)
                .foregroundStyle(Color.muted)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(verbatim: currencySymbol)
                    .font(.display(40, relativeTo: .largeTitle))
                    .foregroundStyle(model.amountText.isEmpty ? Color.muted : Color.ink)
                // The field takes the width of what is typed (a hidden copy sizes it), so the
                // amount stays centred and never shrinks to the placeholder's width.
                Text(verbatim: model.amountText.isEmpty ? "0" : model.amountText)
                    .font(.display(40, relativeTo: .largeTitle))
                    .monospacedDigit()
                    // Room for the cursor: without it the field shrinks its text to fit.
                    .padding(.trailing, 6)
                    .hidden()
                    .overlay {
                        TextField(text: $model.amountText) {
                            Text(verbatim: "0")
                        }
                        .font(.display(40, relativeTo: .largeTitle))
                        .keyboardType(.decimalPad)
                        .focused($amountFocused)
                        .monospacedDigit()
                    }
            }
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .onTapGesture { amountFocused = true }
            if let from = model.fromAccount {
                Text(LocalizedStringResource.transfers("transfer.available \(money(from.balance, from.currency))"))
                    .font(.text(14))
                    .foregroundStyle(Color.muted)
            }
            quickAmounts.padding(.top, 4)
        }
        .padding(.vertical, Spacing.medium)
        .padding(.horizontal, Spacing.medium)
        .background(FilledBorder(RoundedRectangle(cornerRadius: 28, style: .continuous), fill: Color.surface))
    }

    @ViewBuilder var quickAmounts: some View {
        // Four in a row; with large text they wrap onto more rows instead of being cut.
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: Spacing.small)], spacing: Spacing.small) {
            ForEach(TransferModel.quickAmounts, id: \.self) { amount in
                let isOn =
                    model.amountText == amount.formatted(.number.precision(.fractionLength(0...2)).locale(locale))
                Button {
                    model.setAmount(amount, locale: locale)
                } label: {
                    Text(money(amount, model.fromAccount?.currency ?? "USD", whole: true))
                        .font(.text(16, weight: .semibold))
                        .foregroundStyle(isOn ? Color.background : Color.ink)
                        .padding(.vertical, 4)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background {
                            if isOn {
                                Capsule().fill(Color.ink)
                            } else {
                                FilledBorder(Capsule(), fill: Color.surface)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    var noteRow: some View {
        HStack(spacing: Spacing.small + 4) {
            Text(LocalizedStringResource.transfers("transfer.note"))
                .font(.text(16))
                .foregroundStyle(Color.muted)
                .frame(minWidth: 88, alignment: .leading)
                .fixedSize()
            TextField(text: $model.note) {
                Text(LocalizedStringResource.transfers("transfer.note.placeholder"))
            }
            .font(.text(17, weight: .medium))
            .foregroundStyle(Color.ink)
            .focused($noteFocused)
            // The last field of the form: return closes the keyboard.
            .submitLabel(.done)
            .onSubmit { noteFocused = false }
        }
        .padding(.vertical, 14)
    }

    var scheduleRow: some View {
        Toggle(isOn: $model.isScheduled) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: Spacing.small) {
                    Text(LocalizedStringResource.transfers("transfer.schedule"))
                        .font(.text(17, weight: .semibold))
                        .foregroundStyle(Color.ink)
                    Text(LocalizedStringResource.transfers("transfer.schedule.new"))
                        .font(.text(12, weight: .bold))
                        .foregroundStyle(Color.onAccent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Color.accent, in: Capsule())
                }
                Text(LocalizedStringResource.transfers("transfer.schedule.now"))
                    .font(.text(14))
                    .foregroundStyle(Color.muted)
            }
        }
        .tint(Color.hero)
        .padding(.vertical, 12)
    }

    var currencySymbol: String {
        let code = model.fromAccount?.currency ?? "USD"
        return Locale(identifier: locale.identifier + "@currency=\(code)").currencySymbol ?? "$"
    }
}
