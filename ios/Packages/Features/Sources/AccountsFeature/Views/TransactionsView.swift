import Core
import DesignSystem
import SwiftUI

/// One account's transactions ("07 · Movimientos"): search, filter chips, days with their totals
/// and more pages as the user scrolls.
///
/// Every piece is an `@ViewBuilder` function returning `some View`: one concrete type each, so
/// SwiftUI keeps track of what changed (no `AnyView`).
struct TransactionsView: View {
    @Bindable var model: TransactionsViewModel
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        List {
            Section {
                chips
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            ForEach(model.days) { day in
                Section {
                    ForEach(day.transactions) { transaction in
                        row(transaction)
                            .task {
                                if transaction.id == model.paginator.items.last?.id { await model.loadMore() }
                            }
                    }
                } header: {
                    dayHeader(day)
                }
            }
            Section {
                footer
                    .listRowBackground(Color.clear)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.background.ignoresSafeArea())
        .overlay {
            if model.isEmpty {
                emptyState
            }
        }
        .navigationTitle(Text(LocalizedStringResource.accounts("transactions.title")))
        // Under the title, as the mockup; by default iOS 26 moves it to the bottom of the screen.
        .searchable(
            text: $model.searchText, placement: .navigationBarDrawer(displayMode: .always),
            prompt: Text(LocalizedStringResource.accounts("transactions.search"))
        )
        .task {
            if model.paginator.items.isEmpty, model.paginator.hasMore { await model.loadMore() }
        }
        .task(id: model.query) {
            if model.paginator.items.isEmpty, model.paginator.hasMore { await model.loadMore() }
        }
    }

    // MARK: Pieces

    /// One row when the chips fit; a horizontal scroll only when they do not (large text sizes).
    @ViewBuilder private var chips: some View {
        ViewThatFits(in: .horizontal) {
            chipRow
            ScrollView(.horizontal, showsIndicators: false) { chipRow }
        }
    }

    @ViewBuilder private var chipRow: some View {
        HStack(spacing: Spacing.small) {
            chip(.accounts("transactions.filter.this-month"), isOn: model.isThisMonth) {
                model.toggleThisMonth()
            }
            chip(.accounts("transactions.filter.all"), isOn: model.query.kind == nil) {
                model.show(kind: nil)
            }
            chip(.accounts("transactions.filter.income"), isOn: model.query.kind == .credit) {
                model.show(kind: .credit)
            }
            chip(.accounts("transactions.filter.expenses"), isOn: model.query.kind == .debit) {
                model.show(kind: .debit)
            }
        }
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func chip(_ title: LocalizedStringResource, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.text(14, weight: .medium))
                .padding(.horizontal, 14)
                .frame(minHeight: 34)
                .foregroundStyle(isOn ? Color.onAction : Color.ink)
                .background {
                    // The 1 pt border is a filled capsule behind a slightly smaller one, not a
                    // stroke: snapshot rendering draws stray lines beside stroked capsules.
                    Capsule()
                        .fill(isOn ? Color.action : Color.line)
                        .overlay {
                            if !isOn { Capsule().fill(Color.surface).padding(1) }
                        }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    @ViewBuilder private func dayHeader(_ day: TransactionDay) -> some View {
        HStack {
            Text(dayTitle(day.day))
            Spacer()
            Text(signed(day.total))
                .monospacedDigit()
        }
        .font(.text(13, weight: .semibold))
        .foregroundStyle(Color.muted)
    }

    @ViewBuilder private func row(_ transaction: Core.Transaction) -> some View {
        // With the largest text sizes the amount goes under the name instead of breaking in two.
        let texts =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 12))
        HStack(spacing: 12) {
            Image(systemName: transaction.kind == .credit ? "arrow.down.left" : "arrow.up.right")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(transaction.kind == .credit ? Color.onAccent : Color.ink)
                .frame(width: 40, height: 40)
                .background(
                    transaction.kind == .credit ? Color.accent : Color.soft,
                    in: RoundedRectangle(cornerRadius: 12)
                )
                .accessibilityHidden(true)
            texts {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: transaction.description)
                        .font(.text(15, weight: .semibold))
                        .foregroundStyle(Color.ink)
                    Text(kindTitle(transaction.kind))
                        .font(.text(13))
                        .foregroundStyle(Color.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(signed(transaction.signedAmount))
                    .font(.text(15, weight: .bold))
                    .foregroundStyle(Color.ink)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
        .listRowBackground(Color.surface)
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var footer: some View {
        if model.paginator.isLoading {
            HStack(spacing: Spacing.small) {
                CoinFlipLoader(size: 20)
                Text(LocalizedStringResource.accounts("transactions.loading-more"))
            }
            .font(.text(12))
            .foregroundStyle(Color.muted)
            .frame(maxWidth: .infinity)
        } else if let error = model.paginator.error {
            VStack(spacing: Spacing.small) {
                Text(error.feedback.text)
                    .font(.text(13))
                    .foregroundStyle(Color.danger)
                Button(LocalizedStringResource.accounts("accounts.retry")) {
                    Task { await model.loadMore() }
                }
                .font(.text(14, weight: .semibold))
            }
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder private var emptyState: some View {
        ContentUnavailableView {
            Label {
                Text(LocalizedStringResource.accounts("transactions.empty.title"))
            } icon: {
                Image(systemName: "magnifyingglass")
            }
        } description: {
            Text(LocalizedStringResource.accounts("transactions.empty.message"))
        } actions: {
            if model.isFiltering {
                Button(LocalizedStringResource.accounts("transactions.clear")) { model.clearFilters() }
                    .buttonStyle(.bordered)
            }
        }
    }

    // MARK: Formatting

    private func signed(_ amount: Decimal) -> String {
        let text = abs(amount).formatted(.currency(code: model.account.currency).locale(locale))
        return amount < 0 ? "−\(text)" : "+\(text)"
    }

    private func dayTitle(_ day: Date) -> LocalizedStringResource {
        let calendar = model.calendar
        if calendar.isDateInToday(day) { return .accounts("transactions.today") }
        if calendar.isDateInYesterday(day) { return .accounts("transactions.yesterday") }
        var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        style = style.weekday(.abbreviated).day().month(.abbreviated)
        return LocalizedStringResource(stringLiteral: day.formatted(style))
    }

    private func kindTitle(_ kind: Core.Transaction.Kind) -> LocalizedStringResource {
        switch kind {
        case .credit: .accounts("transactions.kind.credit")
        case .debit: .accounts("transactions.kind.debit")
        }
    }
}
