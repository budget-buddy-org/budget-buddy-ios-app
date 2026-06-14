import BudgetBuddyContracts
import SwiftUI

/// The preference field whose picker sheet should be presented.
/// Owned by `SettingsRootView` so the sheet modifier lives outside the `List`.
enum PreferencesPicker: Identifiable {
    case currency, language, timezone
    var id: Self { self }
}

struct AccountPreferencesSection: View {
    @Environment(UserPreferencesStore.self) private var store
    /// Controlled by the parent so the sheet can be attached above the List.
    @Binding var activePicker: PreferencesPicker?
    /// Called when the user taps a per-row reset button; parent performs the save.
    let onReset: (PreferencesPicker) -> Void

    private var deviceDefaults: UserPreferences { UserPreferencesStore.deviceDefaults() }

    var body: some View {
        Section("Account Preferences") {
            switch store.loadState {
            case .idle, .loading:
                HStack {
                    Text("Loading preferences…")
                        .foregroundStyle(.secondary)
                    Spacer()
                    ProgressView()
                }
            case .failed:
                Label("Failed to load preferences", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                Button("Retry", action: retryLoad)
            case .loaded:
                if let prefs = store.preferences {
                    currencyRow(prefs.currency)
                    languageRow(prefs.language)
                    timezoneRow(prefs.timezone)
                }
            }
        }
    }

    // MARK: - Button actions

    private func openCurrencyPicker() { activePicker = .currency }
    private func openLanguagePicker() { activePicker = .language }
    private func openTimezonePicker() { activePicker = .timezone }
    private func retryLoad() { Task { await store.reload() } }
    private func resetCurrency() { onReset(.currency) }
    private func resetLanguage() { onReset(.language) }
    private func resetTimezone() { onReset(.timezone) }

    // MARK: - Rows

    private func currencyRow(_ code: String) -> some View {
        Button(action: openCurrencyPicker) {
            LabeledContent {
                HStack(spacing: 4) {
                    if let currency = Currency.find(code: code) {
                        Text(currency.symbol).foregroundStyle(.secondary)
                    }
                    Text(code).foregroundStyle(.secondary)
                    if code != deviceDefaults.currency {
                        resetButton("Reset currency to device default", action: resetCurrency)
                    }
                }
            } label: {
                Label("Currency", systemImage: "dollarsign.circle").foregroundStyle(.primary)
            }
        }
        .buttonStyle(.plain)
    }

    private func languageRow(_ tag: String) -> some View {
        Button(action: openLanguagePicker) {
            LabeledContent {
                HStack(spacing: 4) {
                    Text(displayName(forLanguage: tag)).foregroundStyle(.secondary)
                    if tag != deviceDefaults.language {
                        resetButton("Reset language to device default", action: resetLanguage)
                    }
                }
            } label: {
                Label("Language", systemImage: "globe").foregroundStyle(.primary)
            }
        }
        .buttonStyle(.plain)
    }

    private func timezoneRow(_ identifier: String) -> some View {
        Button(action: openTimezonePicker) {
            LabeledContent {
                HStack(spacing: 4) {
                    Text(displayName(forTimezone: identifier))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    if identifier != deviceDefaults.timezone {
                        resetButton("Reset timezone to device default", action: resetTimezone)
                    }
                }
            } label: {
                Label("Timezone", systemImage: "clock").foregroundStyle(.primary)
            }
        }
        .buttonStyle(.plain)
    }

    private func resetButton(_ accessibilityLabel: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "arrow.counterclockwise")
                .imageScale(.small)
                .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.secondary)
        .accessibilityLabel(accessibilityLabel)
    }
}

// MARK: - Display name helpers

private func displayName(forLanguage tag: String) -> String {
    let locale = Locale.current
    return locale.localizedString(forLanguageCode: tag) ?? tag
}

private func displayName(forTimezone identifier: String) -> String {
    let tz = TimeZone(identifier: identifier) ?? .current
    return tz.localizedName(for: .generic, locale: .current) ?? identifier
}

// MARK: - Language picker sheet

struct LanguagePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let selectedLanguage: String
    let onSelection: (String) -> Void

    @State private var searchText = ""

    private static let languages: [(tag: String, name: String)] = {
        // Common BCP 47 language tags matching the server schema pattern ^[a-z]{2,3}(-[A-Z]{2})?$
        let tags = [
            "ar", "cs", "da", "de", "el", "en", "en-GB", "en-US", "es", "es-419",
            "fi", "fr", "fr-CA", "he", "hi", "hr", "hu", "id", "it", "ja",
            "ko", "ms", "nl", "no", "pl", "pt", "pt-BR", "ro", "ru", "sk",
            "sv", "th", "tr", "uk", "vi", "zh", "zh-HK", "zh-TW",
        ]
        let locale = Locale.current
        return tags
            .compactMap { tag -> (String, String)? in
                guard let name = locale.localizedString(forLanguageCode: tag) else { return nil }
                return (tag, name)
            }
            .sorted { $0.1 < $1.1 }
    }()

    private var filtered: [(tag: String, name: String)] {
        guard !searchText.isEmpty else { return Self.languages }
        let q = searchText.lowercased()
        return Self.languages.filter { $0.name.lowercased().contains(q) || $0.tag.lowercased().contains(q) }
    }

    var body: some View {
        NavigationStack {
            List(filtered, id: \.tag) { item in
                Button {
                    onSelection(item.tag)
                    dismiss()
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name)
                                .foregroundStyle(.primary)
                            Text(item.tag)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if item.tag == selectedLanguage {
                            Image(systemName: "checkmark")
                                .bold()
                                .foregroundStyle(.tint)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            .searchable(text: $searchText, prompt: "Search languages")
            .navigationTitle("Language")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .toolbar {
                cancelToolbarItem(action: dismiss.callAsFunction)
            }
        }
    }
}

// MARK: - Timezone picker sheet

struct TimezonePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let selectedTimezone: String
    let onSelection: (String) -> Void

    @State private var searchText = ""

    private static let identifiers: [String] = TimeZone.knownTimeZoneIdentifiers.sorted()

    private var filtered: [String] {
        guard !searchText.isEmpty else { return Self.identifiers }
        let q = searchText.lowercased()
        return Self.identifiers.filter { $0.lowercased().contains(q) }
    }

    var body: some View {
        NavigationStack {
            List(filtered, id: \.self) { identifier in
                Button {
                    onSelection(identifier)
                    dismiss()
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(identifier.replacingOccurrences(of: "_", with: " "))
                                .foregroundStyle(.primary)
                            if let tz = TimeZone(identifier: identifier) {
                                Text(tz.localizedName(for: .shortGeneric, locale: .current) ?? "")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if identifier == selectedTimezone {
                            Image(systemName: "checkmark")
                                .bold()
                                .foregroundStyle(.tint)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            .searchable(text: $searchText, prompt: "Search timezones")
            .navigationTitle("Timezone")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .toolbar {
                cancelToolbarItem(action: dismiss.callAsFunction)
            }
        }
    }
}

#Preview {
    @Previewable @State var picker: PreferencesPicker? = nil
    NavigationStack {
        List {
            AccountPreferencesSection(activePicker: $picker, onReset: { _ in })
        }
        .navigationTitle("Settings")
    }
    .environment(UserPreferencesStore(repository: MockUserPreferencesRepository()))
}
