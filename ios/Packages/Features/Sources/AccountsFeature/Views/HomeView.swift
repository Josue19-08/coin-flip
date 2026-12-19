import Core
import DesignSystem
import SwiftUI

/// What the home tab can do besides showing money: the app wires each one to a tab or a screen,
/// because one feature never imports another.
public struct HomeActions {
    public let transfer: () -> Void
    public let accounts: () -> Void
    public let history: () -> Void

    public init(transfer: @escaping () -> Void, accounts: @escaping () -> Void, history: @escaping () -> Void) {
        self.transfer = transfer
        self.accounts = accounts
        self.history = history
    }
}

/// The home tab ("Inicio" in the mockups): a greeting, the total balance with the main accounts,
/// three shortcuts and the latest movements.
public struct HomeTab: View {
    private let flow: AccountsFlow
    private let greetingName: String?
    private let actions: HomeActions

    public init(flow: AccountsFlow, greetingName: String?, actions: HomeActions) {
        self.flow = flow
        self.greetingName = greetingName
        self.actions = actions
    }

    public var body: some View {
        HomeView(model: flow.accounts, recent: flow.recent, greetingName: greetingName, actions: actions)
            .tabItem {
                Label {
                    Text(LocalizedStringResource.accounts("home.tab"))
                } icon: {
                    Image(systemName: "house")
                }
            }
    }
}

struct HomeView: View {
    let model: AccountsViewModel
    let recent: RecentActivityModel
    let greetingName: String?
    let actions: HomeActions
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.medium) {
                header
                content
            }
            .padding(.horizontal, Spacing.medium)
            .padding(.top, Spacing.small)
            .padding(.bottom, Spacing.large)
        }
        .scrollIndicators(.hidden)
        .refreshable { await model.load() }
        .background(Color.background.ignoresSafeArea())
        .task {
            if model.state == .idle { await model.load() }
        }
        .task(id: mainAccountID) {
            if let mainAccountID { await recent.load(accountID: mainAccountID) }
        }
    }

    private var mainAccountID: String? {
        if case .loaded(let summary) = model.state { summary.accounts.first?.id } else { nil }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let greetingName {
                Text(LocalizedStringResource.accounts("home.greeting \(greetingName)"))
                    .font(.text(16))
                    .foregroundStyle(Color.muted)
            }
            Text(LocalizedStringResource.accounts("home.title"))
                .font(.display(30, relativeTo: .largeTitle))
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: States

    @ViewBuilder private var content: some View {
        switch model.state {
        case .idle, .loading:
            AccountsLoadingView().frame(minHeight: 520, alignment: .top)
        case .loaded(let summary):
            balanceCard(summary)
            shortcuts
            recentSection
        case .empty:
            ContentUnavailableView {
                Label {
                    Text(LocalizedStringResource.accounts("accounts.empty.title"))
                } icon: {
                    Image(systemName: "building.columns")
                }
            } description: {
                Text(LocalizedStringResource.accounts("accounts.empty.message"))
            }
        case .failed(let message):
            LoadFailedView(title: .accounts("accounts.error.title"), message: message.text) {
                Task { await model.load() }
            }
            .frame(minHeight: 480)
        }
    }

    // MARK: Balance

    /// The brand's dark card: the total (one line per currency) and the main accounts below it.
    private func balanceCard(_ summary: AccountsSummary) -> some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            Text(LocalizedStringResource.accounts("home.total"))
                .font(.text(15))
                .opacity(0.85)
            VStack(alignment: .leading, spacing: 2) {
                ForEach(summary.totals.keys.sorted(), id: \.self) { currency in
                    Text((summary.totals[currency] ?? .zero).formatted(.currency(code: currency).locale(locale)))
                        .font(.display(34, relativeTo: .largeTitle))
                        .monospacedDigit()
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .privacySensitive()
                }
            }
            accountLines(summary.accounts)
        }
        .foregroundStyle(Color.onHero)
        .padding(Spacing.large - 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color.hero)
                .overlay(alignment: .bottomTrailing) {
                    Circle()
                        .fill(Color.accent)
                        .frame(width: 112, height: 112)
                        .offset(x: -16, y: 50)
                        .accessibilityHidden(true)
                }
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .accessibilityElement(children: .combine)
    }

    /// The first two accounts, side by side; stacked with accessibility text sizes.
    private func accountLines(_ accounts: [Account]) -> some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.small))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.large - 4))
        return layout {
            ForEach(accounts.prefix(2)) { account in
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: account.name)
                        .font(.text(14))
                        .opacity(0.85)
                    Text(account.balance.formatted(.currency(code: account.currency).locale(locale)))
                        .font(.text(15, weight: .bold))
                        .monospacedDigit()
                        .privacySensitive()
                }
            }
        }
    }

    // MARK: Shortcuts

    /// "Transfer" as the big lime tile, "History" and "Accounts" stacked beside it.
    @ViewBuilder private var shortcuts: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Spacing.small + 4))
            : AnyLayout(HStackLayout(spacing: Spacing.small + 4))
        layout {
            Button(action: actions.transfer) {
                VStack(alignment: .leading, spacing: Spacing.medium) {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Color.accent)
                        .frame(width: 44, height: 44)
                        .background(Color.hero, in: RoundedRectangle(cornerRadius: 14))
                        .accessibilityHidden(true)
                    Spacer(minLength: 0)
                    Text(LocalizedStringResource.accounts("quick.transfer"))
                        .font(.display(20, relativeTo: .title3))
                        .foregroundStyle(Color.onAccent)
                }
                .padding(Spacing.medium)
                .frame(maxWidth: .infinity, minHeight: 138, alignment: .leading)
                .background(Color.accent, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            }
            .buttonStyle(.plain)
            VStack(spacing: Spacing.small + 4) {
                smallTile("clock", .accounts("quick.history"), action: actions.history)
                smallTile("creditcard", .accounts("accounts.title"), action: actions.accounts)
            }
        }
    }

    private func smallTile(
        _ systemImage: String, _ title: LocalizedStringResource, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: Spacing.small + 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 18, weight: .medium))
                    .accessibilityHidden(true)
                Text(title).font(.text(16, weight: .semibold))
                Spacer(minLength: 0)
            }
            .foregroundStyle(Color.ink)
            .padding(.horizontal, Spacing.medium)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .background(FilledBorder(RoundedRectangle(cornerRadius: 22, style: .continuous), fill: Color.surface))
        }
        .buttonStyle(.plain)
    }

    // MARK: Recent

    @ViewBuilder private var recentSection: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(LocalizedStringResource.accounts("home.recent"))
                .font(.display(20, relativeTo: .title3))
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button(LocalizedStringResource.accounts("home.see-all"), action: actions.history)
                .font(.text(15, weight: .semibold))
                .foregroundStyle(Color.ink)
        }
        .padding(.top, Spacing.small)
        if recent.items.isEmpty {
            if recent.hasLoaded {
                Text(LocalizedStringResource.accounts("home.recent.empty"))
                    .font(.text(15))
                    .foregroundStyle(Color.muted)
            }
        } else {
            VStack(spacing: 0) {
                ForEach(Array(recent.items.enumerated()), id: \.element.id) { index, transaction in
                    if index > 0 { GroupDivider() }
                    row(transaction)
                }
            }
        }
    }

    private func row(_ transaction: Core.Transaction) -> some View {
        HStack(spacing: Spacing.small + 4) {
            Image(systemName: transaction.kind == .credit ? "arrow.down.left" : "arrow.up.right")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(transaction.kind == .credit ? Color.ink : Color.onAccent)
                .frame(width: 40, height: 40)
                .background(
                    transaction.kind == .credit ? Color.soft : Color.accent.opacity(0.45),
                    in: RoundedRectangle(cornerRadius: 12)
                )
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: transaction.description)
                    .font(.text(16, weight: .semibold))
                    .foregroundStyle(Color.ink)
                Text(subtitle(transaction))
                    .font(.text(14))
                    .foregroundStyle(Color.muted)
            }
            Spacer(minLength: Spacing.small)
            Text(signed(transaction))
                .font(.text(16, weight: .bold))
                .foregroundStyle(Color.ink)
                .monospacedDigit()
                .privacySensitive()
        }
        .padding(.vertical, Spacing.small + 2)
        .accessibilityElement(children: .combine)
    }

    // MARK: Formatting

    /// "Today · Income".
    private func subtitle(_ transaction: Core.Transaction) -> String {
        let kind: LocalizedStringResource =
            transaction.kind == .credit ? .accounts("transactions.kind.credit") : .accounts("transactions.kind.debit")
        return "\(day(transaction.occurredAt)) · \(kind.string(in: locale))"
    }

    private func day(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return LocalizedStringResource.accounts("transactions.today").string(in: locale)
        }
        if calendar.isDateInYesterday(date) {
            return LocalizedStringResource.accounts("transactions.yesterday").string(in: locale)
        }
        return date.formatted(Date.FormatStyle(locale: locale).day().month(.abbreviated))
    }

    private func signed(_ transaction: Core.Transaction) -> String {
        let text = transaction.amount.formatted(.currency(code: transaction.currency).locale(locale))
        return transaction.kind == .credit ? "+\(text)" : "−\(text)"
    }
}
