import Core
import DesignSystem
import SwiftUI

/// The Accounts tab: its navigation stack, the "Accounts | Cards" selector (mockups 06 and 09),
/// the dashboard and the transactions screens. The app hands in the cards screen, because one
/// feature never imports another.
public struct AccountsTab<Cards: View>: View {
    @Bindable private var flow: AccountsFlow
    private let cards: Cards
    @State private var section = Section.accounts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum Section: Hashable {
        case accounts
        case cards
    }

    public init(flow: AccountsFlow, @ViewBuilder cards: () -> Cards) {
        self.flow = flow
        self.cards = cards()
    }

    /// Accounts come from the left and Cards from the right, like turning pages.
    private func slide(from edge: Edge) -> AnyTransition {
        reduceMotion ? .opacity : .move(edge: edge).combined(with: .opacity)
    }

    public var body: some View {
        NavigationStack(path: $flow.path) {
            ZStack {
                switch section {
                case .accounts:
                    AccountsView(model: flow.accounts, masker: flow.masker) { flow.showTransactions(of: $0) }
                        .transition(slide(from: .leading))
                case .cards:
                    cards
                        .navigationTitle(Text(LocalizedStringResource.accounts("accounts.title")))
                        .transition(slide(from: .trailing))
                }
            }
            .background(Color.background.ignoresSafeArea())
            .safeAreaInset(edge: .top, spacing: 0) {
                Picker(selection: $section.animation(reduceMotion ? nil : .snappy(duration: 0.32))) {
                    Text(LocalizedStringResource.accounts("accounts.segment.accounts")).tag(Section.accounts)
                    Text(LocalizedStringResource.accounts("accounts.segment.cards")).tag(Section.cards)
                } label: {
                    EmptyView()
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, Spacing.medium)
                .padding(.bottom, Spacing.small)
            }
            .navigationDestination(for: AccountsRoute.self) { route in
                switch route {
                case .transactions(let accountID):
                    if let model = flow.transactions[accountID] {
                        TransactionsView(model: model)
                    }
                }
            }
        }
        .tabItem {
            Label {
                Text(LocalizedStringResource.accounts("accounts.title"))
            } icon: {
                Image(systemName: "creditcard")
            }
        }
    }
}

/// The dashboard ("06 · Cuentas"): total balance and one card per account.
struct AccountsView: View {
    let model: AccountsViewModel
    let masker: any AccountMasker
    let onSelect: (Account) -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        // Every state scrolls: the large title then looks the same in all of them, and pull to
        // refresh also works on the error and empty states.
        ScrollView {
            if model.state.isLoaded {
                content
            } else {
                // Loading, error and empty fill the screen, so their content can sit centred.
                content.containerRelativeFrame(.vertical, alignment: .top)
            }
        }
        .refreshable { await model.load() }
        .navigationTitle(Text(LocalizedStringResource.accounts("accounts.title")))
        .background(Color.background.ignoresSafeArea())
        .task {
            if model.state == .idle { await model.load() }
        }
    }

    @ViewBuilder private var content: some View {
        switch model.state {
        case .idle, .loading:
            AccountsLoadingView()
        case .loaded(let summary):
            VStack(spacing: Spacing.small + 4) {
                totalHeader(summary)
                ForEach(Array(summary.accounts.enumerated()), id: \.element.id) { index, account in
                    Button {
                        onSelect(account)
                    } label: {
                        AccountCard(
                            account: account, maskedNumber: masker.maskedAccountNumber(account.number),
                            isPrimary: index == 0)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Spacing.medium)
            .padding(.bottom, Spacing.large)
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
            LoadFailedView(
                title: .accounts("accounts.error.title"),
                message: message.text
            ) {
                Task { await model.load() }
            }
        }
    }

    /// "Total balance" above the cards; one line per currency.
    @ViewBuilder private func totalHeader(_ summary: AccountsSummary) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(LocalizedStringResource.accounts("accounts.total"))
                .font(.text(13))
                .foregroundStyle(Color.muted)
            ForEach(summary.totals.keys.sorted(), id: \.self) { currency in
                Text((summary.totals[currency] ?? .zero).formatted(.currency(code: currency).locale(locale)))
                    .font(.display(30, relativeTo: .largeTitle))
                    .foregroundStyle(Color.ink)
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    // "Hide balances" redacts every view marked like this (`.redacted(reason: .privacy)`).
                    .privacySensitive()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
        .padding(.top, 2)
        .accessibilityElement(children: .combine)
    }
}

/// One account: the first in the brand's dark colours, the rest light.
struct AccountCard: View {
    let account: Account
    let maskedNumber: String
    let isPrimary: Bool
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small + 4) {
            HStack {
                Text(verbatim: account.name)
                    .font(.text(13, weight: .semibold))
                Spacer()
                Text(verbatim: maskedNumber)
                    .font(.text(12))
                    .foregroundStyle(isPrimary ? Color.onHero.opacity(0.75) : Color.muted)
                    .monospacedDigit()
            }
            Text(account.balance.formatted(.currency(code: account.currency).locale(locale)))
                .font(.display(27, relativeTo: .title))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .privacySensitive()
            Text(LocalizedStringResource.accounts("accounts.available"))
                .font(.text(12))
                .foregroundStyle(isPrimary ? Color.onHero.opacity(0.75) : Color.muted)
        }
        .foregroundStyle(isPrimary ? Color.onHero : Color.ink)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if isPrimary {
                RoundedRectangle(cornerRadius: 24)
                    .fill(Color.hero)
                    .overlay(alignment: .bottomTrailing) {
                        Circle()
                            .fill(Color.accent)
                            .frame(width: 118, height: 118)
                            .offset(x: -26, y: 44)
                            .accessibilityHidden(true)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 24))
            } else {
                RoundedRectangle(cornerRadius: 24)
                    .fill(Color.surface)
                    .strokeBorder(Color.line)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 24))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Text(LocalizedStringResource.accounts("accounts.card.hint")))
    }
}

/// "20 · Cargando": the logo, a line of text and grey blocks shaped like the content.
struct AccountsLoadingView: View {
    var body: some View {
        VStack(spacing: Spacing.medium - 2) {
            HStack(spacing: 10) {
                CoinFlipLoader(size: 34)
                Text(LocalizedStringResource.accounts("accounts.loading"))
                    .font(.text(14, weight: .semibold))
                    .foregroundStyle(Color.ink.opacity(0.8))
            }
            .frame(height: 40)
            skeleton(height: 150, radius: 26)
            HStack(spacing: 10) {
                skeleton(height: 96, radius: 22)
                skeleton(height: 96, radius: 22)
            }
            ForEach(0..<3, id: \.self) { _ in
                HStack(spacing: 12) {
                    skeleton(height: 40, radius: 12).frame(width: 40)
                    VStack(alignment: .leading, spacing: 8) {
                        skeleton(height: 12, radius: 6).frame(maxWidth: 180)
                        skeleton(height: 10, radius: 5).frame(maxWidth: 100)
                    }
                    Spacer()
                    skeleton(height: 14, radius: 7).frame(width: 60)
                }
            }
            Spacer()
        }
        .padding(.horizontal, Spacing.medium)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(LocalizedStringResource.accounts("accounts.loading")))
    }

    private func skeleton(height: CGFloat, radius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: radius)
            .fill(Color.soft)
            .frame(maxWidth: .infinity)
            .frame(height: height)
    }
}

/// "22 · Error al cargar": the logo with its coin out, what happened and a retry button.
struct LoadFailedView: View {
    let title: LocalizedStringResource
    let message: LocalizedStringResource
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            CoinFlipLogo(height: 96, showsWordmark: false)
                .rotationEffect(.degrees(8))
                .accessibilityHidden(true)
            Text(title)
                .font(.display(20, relativeTo: .title2))
                .foregroundStyle(Color.ink)
                .padding(.top, Spacing.large)
            Text(message)
                .font(.text(14))
                .foregroundStyle(Color.muted)
                .padding(.top, 10)
            Spacer()
            Button(action: retry) {
                Label {
                    Text(LocalizedStringResource.accounts("accounts.retry"))
                } icon: {
                    Image(systemName: "arrow.clockwise")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .multilineTextAlignment(.center)
        .padding(Spacing.medium)
    }
}

extension ViewState {
    /// `true` once there is content to scroll through.
    var isLoaded: Bool {
        if case .loaded = self { return true }
        return false
    }
}
