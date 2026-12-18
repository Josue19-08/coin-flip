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

/// "Help" from the sign-in screen: searchable questions with their answers.
struct HelpView: View {
    @State private var query = ""
    @State private var expanded: HelpTopic.ID? = HelpTopic.all.first?.id
    @Environment(\.locale) private var locale

    var body: some View {
        let topics = HelpTopic.matching(query, locale: locale)
        List {
            Section {
                ForEach(topics) { topic in
                    DisclosureGroup(
                        isExpanded: Binding(
                            get: { expanded == topic.id },
                            set: { expanded = $0 ? topic.id : nil }
                        )
                    ) {
                        Text(topic.answer)
                            .font(.text(15))
                            .foregroundStyle(Color.muted)
                    } label: {
                        Text(topic.question)
                            .font(.text(16, weight: .semibold))
                            .foregroundStyle(Color.ink)
                    }
                }
            } header: {
                Text(LocalizedStringResource.login("help.section"))
            }
        }
        .overlay {
            if topics.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .searchable(text: $query, prompt: Text(LocalizedStringResource.login("help.search")))
        .navigationTitle(Text(LocalizedStringResource.login("help.title")))
        .navigationBarTitleDisplayMode(.large)
        .toolbar(.visible, for: .navigationBar)
    }
}
