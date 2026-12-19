import DesignSystem
import SwiftUI

/// One fixed question of "Help" (RF-15). The texts live in the String Catalog, so they follow
/// the app's language.
struct HelpTopic: Identifiable, Equatable {
    let id: String

    var question: LocalizedStringResource { Self.text("help.\(id).question") }
    var answer: LocalizedStringResource { Self.text("help.\(id).answer") }

    /// Takes the key as a `String`: an interpolated literal passed straight to `.login` would
    /// become a format key ("help.%@.question") and never find its text.
    private static func text(_ key: String) -> LocalizedStringResource {
        .login(String.LocalizationValue(key))
    }

    static let all = ["block-card", "face-id", "duplicate", "forgot-pin"].map(HelpTopic.init)

    /// Topics whose question or answer contains `query`, ignoring case and accents.
    static func matching(_ query: String, in topics: [HelpTopic] = all, locale: Locale) -> [HelpTopic] {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return topics }
        return topics.filter { topic in
            [topic.question, topic.answer].contains { resource in
                var resource = resource
                resource.locale = locale
                return String(localized: resource).range(
                    of: query, options: [.caseInsensitive, .diacriticInsensitive], locale: locale) != nil
            }
        }
    }
}

/// "Help" from the sign-in screen (mockup "Ayuda"): a search field, then the questions in one
/// white card; tapping a question opens its answer.
struct HelpView: View {
    @State private var query = ""
    @FocusState private var searchFocused: Bool
    @State private var expanded: HelpTopic.ID? = HelpTopic.all.first?.id
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let topics = HelpTopic.matching(query, locale: locale)
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.medium) {
                searchField
                if topics.isEmpty {
                    ContentUnavailableView.search(text: query)
                        .padding(.top, Spacing.large)
                } else {
                    GroupHeader(.login("help.section"))
                        .padding(.top, Spacing.small)
                    GroupCard {
                        ForEach(Array(topics.enumerated()), id: \.element.id) { index, topic in
                            if index > 0 { GroupDivider() }
                            row(topic)
                        }
                    }
                }
            }
            .padding(.horizontal, Spacing.medium)
            .padding(.bottom, Spacing.large)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.background.ignoresSafeArea())
        .navigationTitle(Text(LocalizedStringResource.login("help.title")))
        .navigationBarTitleDisplayMode(.large)
        .toolbar(.visible, for: .navigationBar)
    }

    private var searchField: some View {
        HStack(spacing: Spacing.small) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.muted)
                .accessibilityHidden(true)
            TextField(text: $query) {
                Text(LocalizedStringResource.login("help.search"))
            }
            .font(.text(17))
            .autocorrectionDisabled()
            .focused($searchFocused)
            .submitLabel(.search)
            .onSubmit { searchFocused = false }
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Color.muted)
                }
                .accessibilityLabel(Text(LocalizedStringResource.login("help.clear")))
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 48)
        .background(Color.soft, in: RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
    }

    private func row(_ topic: HelpTopic) -> some View {
        let isOpen = expanded == topic.id
        return VStack(alignment: .leading, spacing: Spacing.small) {
            Button {
                withAnimation(reduceMotion ? .none : .snappy) { expanded = isOpen ? nil : topic.id }
            } label: {
                HStack(alignment: .firstTextBaseline) {
                    Text(topic.question)
                        .font(.text(17, weight: isOpen ? .semibold : .regular))
                        .foregroundStyle(Color.ink)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: Spacing.small)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.muted)
                        .rotationEffect(.degrees(isOpen ? 90 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(Text(LocalizedStringResource.login(isOpen ? "help.expanded" : "help.collapsed")))
            if isOpen {
                Text(topic.answer)
                    .font(.text(15))
                    .foregroundStyle(Color.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
        }
        .padding(.vertical, 16)
    }
}
