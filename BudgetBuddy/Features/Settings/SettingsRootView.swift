import FactoryKit
import SwiftUI

struct SettingsRootView: View {
    @Environment(RootCoordinator.self) private var coordinator
    @State private var model = SettingsFeatureModel()

    var body: some View {
        @Bindable var model = model
        return List {
            if coordinator.sessionState == .demo {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("Demo Mode Active", systemImage: "play.rectangle.fill")
                            .font(.headline)
                            .foregroundStyle(.orange)
                        Text("You're exploring BudgetBuddy with sample data. No real account is connected.")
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
            }

            Section("About") {
                LabeledContent("Version", value: model.appVersion)
                LabeledContent("Build", value: model.buildNumber)
            }

            Section {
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
            }
        }
        .listStyle(.inset)
        .navigationTitle("Settings")
#if os(macOS)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
#endif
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
}
