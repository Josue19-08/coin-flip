import AppSecurity
import Core
import DesignSystem
import SwiftUI

/// The Settings tab ("Ajustes" in the mockups): who is signed in, what protects the app, the
/// language and the quick panel's side, and the ways out. The app hands in the data and the two
/// actions, because one feature never imports another.
public struct SettingsTab: View {
    private let profile: UserProfile?
    private let security: SecurityOverview
    private let onSignOut: @MainActor () async -> Void
    private let onForgetDevice: @MainActor () async -> Void

    @Environment(AppPreferences.self) private var preferences
    @Environment(\.locale) private var locale
    @AppStorage(QuickAccessEdge.storageKey) private var edge = QuickAccessEdge.trailing
    @State private var confirmsForget = false

    public init(
        profile: UserProfile?,
        biometricKind: BiometricKind,
        hasPin: Bool,
        onSignOut: @escaping @MainActor () async -> Void,
        onForgetDevice: @escaping @MainActor () async -> Void
    ) {
        self.profile = profile
        security = SecurityOverview(biometricKind: biometricKind, hasPin: hasPin)
        self.onSignOut = onSignOut
        self.onForgetDevice = onForgetDevice
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.medium) {
                    profileCard
                    securitySection
                    preferencesSection
                    signOutSection
                    Text(
                        LocalizedStringResource.settings(
                            "settings.version \(AppVersion().short) \(AppVersion().build)")
                    )
                    .font(.text(14))
                    .foregroundStyle(Color.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.top, Spacing.small)
                }
                .padding(.horizontal, Spacing.medium)
                .padding(.bottom, Spacing.large)
            }
            .scrollIndicators(.hidden)
            .background(Color.background.ignoresSafeArea())
            .navigationTitle(Text(LocalizedStringResource.settings("settings.title")))
            .navigationBarTitleDisplayMode(.large)
            .confirmationDialog(
                Text(LocalizedStringResource.settings("settings.forget.title")),
                isPresented: $confirmsForget,
                titleVisibility: .visible
            ) {
                Button(LocalizedStringResource.settings("settings.forget"), role: .destructive) {
                    Task { await onForgetDevice() }
                }
                Button(LocalizedStringResource.settings("settings.cancel"), role: .cancel) {}
            } message: {
                Text(LocalizedStringResource.settings("settings.forget.message"))
            }
        }
        .tabItem {
            Label {
                Text(LocalizedStringResource.settings("settings.tab"))
            } icon: {
                Image(systemName: "slider.horizontal.3")
            }
        }
    }

    // MARK: Profile

    private var profileCard: some View {
        HStack(spacing: Spacing.medium) {
            Text(verbatim: profile?.initials ?? "")
                .font(.display(22, relativeTo: .title2))
                .foregroundStyle(Color.accent)
                .frame(width: 64, height: 64)
                .background(Color.hero, in: Circle())
                .overlay {
                    if profile == nil {
                        Image(systemName: "person.fill")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(Color.accent)
                    }
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                if let profile {
                    Text(verbatim: profile.displayName).font(.display(20, relativeTo: .title3))
                } else {
                    Text(LocalizedStringResource.settings("settings.profile.unknown"))
                        .font(.display(20, relativeTo: .title3))
                }
                Text(LocalizedStringResource.settings("settings.profile.caption"))
                    .font(.text(15))
                    .foregroundStyle(Color.muted)
            }
            .foregroundStyle(Color.ink)
            Spacer(minLength: 0)
        }
        .padding(Spacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    // MARK: Security

    private var securitySection: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            GroupHeader(.settings("settings.security"))
            GroupCard {
                SettingsRow(
                    systemImage: security.biometricSymbol, title: security.biometricTitle,
                    value: Text(security.biometricValue), emphasized: true)
                GroupDivider()
                SettingsRow(
                    systemImage: "lock", title: .settings("settings.pin"),
                    value: Text(security.pinValue), emphasized: true)
                GroupDivider()
                SettingsRow(
                    systemImage: "clock", title: .settings("settings.autolock"),
                    value: Text(LocalizedStringResource.settings("settings.autolock.value")), emphasized: true)
            }
            Text(LocalizedStringResource.settings("settings.autolock.footnote"))
                .font(.text(13))
                .foregroundStyle(Color.muted)
                .padding(.horizontal, Spacing.medium)
        }
    }

    // MARK: Preferences

    private var preferencesSection: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            GroupHeader(.settings("settings.preferences"))
            GroupCard {
                languageRow
                GroupDivider()
                edgeRow
            }
        }
    }

    /// Picking a language redraws the whole app at once: the root view reads it from `preferences`.
    private var languageRow: some View {
        Menu {
            Picker(selection: Bindable(preferences).language) {
                ForEach(AppLanguage.allCases, id: \.self) { language in
                    languageName(language).tag(language)
                }
            } label: {
                EmptyView()
            }
        } label: {
            SettingsRow(
                systemImage: "globe", title: .settings("settings.language"),
                value: languageName(preferences.language), showsChevron: true)
        }
        .buttonStyle(.plain)
    }

    private var edgeRow: some View {
        Menu {
            Picker(selection: $edge) {
                ForEach(QuickAccessEdge.allCases, id: \.self) { edge in
                    edgeName(edge).tag(edge)
                }
            } label: {
                EmptyView()
            }
        } label: {
            SettingsRow(
                systemImage: "sidebar.right", title: .settings("settings.edge"),
                value: edgeName(edge), showsChevron: true)
        }
        .buttonStyle(.plain)
    }

    /// Languages are shown in their own name, whatever the app's language is.
    private func languageName(_ language: AppLanguage) -> Text {
        switch language {
        case .system: Text(LocalizedStringResource.settings("settings.language.system"))
        case .english: Text(verbatim: "English")
        case .spanish: Text(verbatim: "Español")
        }
    }

    private func edgeName(_ edge: QuickAccessEdge) -> Text {
        switch edge {
        case .leading: Text(LocalizedStringResource.settings("settings.edge.leading"))
        case .trailing: Text(LocalizedStringResource.settings("settings.edge.trailing"))
        }
    }

    // MARK: Ways out

    private var signOutSection: some View {
        VStack(spacing: Spacing.small + 4) {
            Button {
                Task { await onSignOut() }
            } label: {
                Text(LocalizedStringResource.settings("settings.sign-out"))
                    .font(.text(17, weight: .semibold))
                    .foregroundStyle(Color.danger)
                    .frame(maxWidth: .infinity, minHeight: TouchTarget.control)
                    .background(Color.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            }
            .buttonStyle(.plain)
            Button {
                confirmsForget = true
            } label: {
                Text(LocalizedStringResource.settings("settings.forget"))
                    .font(.text(15, weight: .semibold))
                    .foregroundStyle(Color.danger)
                    .frame(maxWidth: .infinity, minHeight: TouchTarget.minimum)
            }
            .buttonStyle(.plain)
            Text(LocalizedStringResource.settings("settings.forget.footnote"))
                .font(.text(13))
                .foregroundStyle(Color.muted)
                .multilineTextAlignment(.center)
        }
        .padding(.top, Spacing.small)
    }
}
