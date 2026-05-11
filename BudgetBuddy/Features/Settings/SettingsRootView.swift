import FactoryKit
import SwiftUI

struct SettingsRootView: View {
    @Environment(RootCoordinator.self) private var coordinator
    @State private var model = SettingsFeatureModel()

    var body: some View {
        @Bindable var model = model
        return List {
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

            RuntimeEnvironmentEditorView(
                applyButtonTitle: "Apply and Sign Out",
                applyDescription: "Switch the API and OIDC issuer at runtime. Saving changes signs out the current session immediately."
            )

            Section("About") {
                LabeledContent("Version", value: model.appVersion)
                LabeledContent("Build", value: model.buildNumber)
            }

            Section {
                Button(role: .destructive) {
                    Task { await coordinator.signOut() }
                } label: {
                    HStack {
                        Spacer()
                        Text("Sign Out")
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
