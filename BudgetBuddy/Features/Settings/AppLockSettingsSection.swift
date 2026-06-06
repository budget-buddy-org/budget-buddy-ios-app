import SwiftUI

struct AppLockSettingsSection: View {
    @Environment(AppLockCoordinator.self) private var coordinator

    var body: some View {
        Section {
            Toggle(toggleLabel, isOn: Binding(
                get: { coordinator.isEnabled },
                set: { coordinator.setAppLockEnabled($0) }
            ))
            .accessibilityIdentifier(AID.AppLock.appLockToggle)
            .disabled(!coordinator.canEvaluate)

            if !coordinator.canEvaluate {
                Text("Set a device passcode in Settings to enable app lock.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Security")
        } footer: {
            Text("Require \(unlockMethod) to open BudgetBuddy.")
        }
    }

    private var toggleLabel: String {
        "Require \(unlockMethod)"
    }

    private var unlockMethod: String {
        switch coordinator.biometricType {
        case .faceID: "Face ID"
        case .touchID: "Touch ID"
        case .none: "Passcode"
        }
    }
}

#Preview {
    NavigationStack {
        List {
            AppLockSettingsSection()
        }
        .navigationTitle("Settings")
    }
    .environment(AppLockCoordinator())
}
