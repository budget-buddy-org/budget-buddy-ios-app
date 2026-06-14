import BudgetBuddyContracts
import BudgetBuddySharedUI
import FactoryKit
import SwiftUI

struct SettingsRootView: View {
    @Environment(RootCoordinator.self) private var coordinator
    @Environment(UserPreferencesStore.self) private var userPreferencesStore
    @State private var model = SettingsFeatureModel()
    @State private var showDeleteAccountConfirmation = false
    @State private var deleteAccountError: String?
    @State private var activePreferencesPicker: PreferencesPicker?
    @State private var preferencesUpdateError: String?

    var body: some View {
        @Bindable var model = model
        List {
            if coordinator.sessionState == .demo {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("Demo Mode Active", systemImage: "play.rectangle.fill")
                            .font(.headline)
                            .foregroundStyle(.orange)
                        Text("You’re exploring BudgetBuddy with sample data. No real account is connected.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Button("Sign In to Get Started") {
                            coordinator.exitDemo()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(.vertical, 8)
                }
            }

            Section("Appearance") {
                Picker("Theme", selection: $model.colorSchemePreference) {
                    ForEach(ColorSchemePreference.allCases, id: \.self) { pref in
                        Text(pref.label).tag(pref)
                    }
                }
                .accessibilityIdentifier(AID.Settings.themePicker)
            }

            if coordinator.sessionState != .demo {
                AccountPreferencesSection(activePicker: $activePreferencesPicker, onReset: resetPreference)
            }

            Section("Connectivity") {
                HStack {
                    Label(
                        "Network",
                        systemImage: coordinator.connectivityMonitor.isConnected ? "wifi" : "wifi.slash"
                    )
                    Spacer()
                    Text(coordinator.connectivityMonitor.isConnected ? "Connected" : "Offline")
                        .foregroundStyle(coordinator.connectivityMonitor.isConnected ? .green : .orange)
                        .font(.subheadline)
                }
            }

            if coordinator.sessionState != .demo {
                RuntimeEnvironmentEditorView(
                    applyButtonTitle: "Apply and Sign Out",
                    applyDescription: "Switch the API and OIDC issuer at runtime. Saving changes signs out the current session immediately."
                )
                AppLockSettingsSection()
            }

            Section("About") {
                LabeledContent("Version", value: model.appVersion)
                LabeledContent("Build", value: model.buildNumber)
            }

            Section {
                if coordinator.sessionState != .demo {
                    Button(role: .destructive) {
                        showDeleteAccountConfirmation = true
                    } label: {
                        HStack {
                            Spacer()
                            Text("Delete Account")
                            Spacer()
                        }
                    }
                    .destructiveConfirmation(
                        "Delete Account?",
                        isPresented: $showDeleteAccountConfirmation,
                        confirmTitle: "Delete Account",
                        message: "This permanently deletes your account and all data. This action cannot be undone."
                    ) {
                        Task {
                            do {
                                try await coordinator.deleteAccount()
                            } catch {
                                deleteAccountError = error.localizedDescription
                            }
                        }
                    }
                    .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                }
                Button(role: .destructive) {
                    Task {
                        if coordinator.sessionState == .demo {
                            coordinator.exitDemo()
                        } else {
                            await coordinator.signOut()
                        }
                    }
                } label: {
                    HStack {
                        Spacer()
                        Text(coordinator.sessionState == .demo ? "Exit Demo" : "Sign Out")
                        Spacer()
                    }
                }
                .accessibilityIdentifier(coordinator.sessionState == .demo ? AID.Settings.exitDemoButton : AID.Settings.signOutButton)
                .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
            }
        }
        .appListStyle()
        .navigationTitle("Settings")
        .sheet(item: $activePreferencesPicker) { picker in
            preferencesPickerSheet(for: picker)
        }
        .alert(
            "Update Preferences Failed",
            isPresented: Binding(get: { preferencesUpdateError != nil }, set: { if !$0 { preferencesUpdateError = nil } }),
            actions: { Button("OK", role: .cancel) { /* alert dismissal is handled by the role */ } },
            message: { Text(preferencesUpdateError ?? "") }
        )
        .alert(
            "Delete Account Failed",
            isPresented: Binding(get: { deleteAccountError != nil }, set: { if !$0 { deleteAccountError = nil } }),
            actions: { Button("OK", role: .cancel) { /* alert dismissal is handled by the role */ } },
            message: { Text(deleteAccountError ?? "") }
        )
#if os(macOS)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
#endif
    }

    @ViewBuilder
    private func preferencesPickerSheet(for picker: PreferencesPicker) -> some View {
        if let prefs = userPreferencesStore.preferences {
            switch picker {
            case .currency:
                CurrencyList(
                    preselectedCurrency: Currency.find(code: prefs.currency),
                    onSelection: { currency in
                        activePreferencesPicker = nil
                        savePreferences(language: prefs.language, currency: currency.code, timezone: prefs.timezone)
                    }
                )
            case .language:
                LanguagePickerSheet(
                    selectedLanguage: prefs.language,
                    onSelection: { language in
                        activePreferencesPicker = nil
                        savePreferences(language: language, currency: prefs.currency, timezone: prefs.timezone)
                    }
                )
            case .timezone:
                TimezonePickerSheet(
                    selectedTimezone: prefs.timezone,
                    onSelection: { timezone in
                        activePreferencesPicker = nil
                        savePreferences(language: prefs.language, currency: prefs.currency, timezone: timezone)
                    }
                )
            }
        }
    }

    private func savePreferences(language: String, currency: String, timezone: String) {
        Task {
            do {
                try await userPreferencesStore.update(language: language, currency: currency, timezone: timezone)
            } catch {
                preferencesUpdateError = error.localizedDescription
            }
        }
    }

    private func resetPreference(_ picker: PreferencesPicker) {
        guard let prefs = userPreferencesStore.preferences else { return }
        let defaults = UserPreferencesStore.deviceDefaults()
        switch picker {
        case .currency:
            savePreferences(language: prefs.language, currency: defaults.currency, timezone: prefs.timezone)
        case .language:
            savePreferences(language: defaults.language, currency: prefs.currency, timezone: prefs.timezone)
        case .timezone:
            savePreferences(language: prefs.language, currency: prefs.currency, timezone: defaults.timezone)
        }
    }
}

@MainActor
@Observable
private final class SettingsFeatureModel {
    private let store: PreferencesStore

    var colorSchemePreference: ColorSchemePreference {
        didSet { store.setColorSchemePreference(colorSchemePreference) }
    }

    let appVersion: String
    let buildNumber: String

    init(store: PreferencesStore? = nil) {
        let resolved = store ?? Container.shared.preferencesStore()
        self.store = resolved
        self.colorSchemePreference = resolved.colorSchemePreference

        let bundle = Bundle.main
        appVersion = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        buildNumber = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
    }
}

#Preview {
    NavigationStack { SettingsRootView() }
        .environment(RootCoordinator(connectivityMonitor: MockConnectivityMonitor()))
        .environment(AppLockCoordinator())
        .environment(UserPreferencesStore(repository: MockUserPreferencesRepository()))
}
