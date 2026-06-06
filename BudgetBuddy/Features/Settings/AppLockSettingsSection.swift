import SwiftUI

struct AppLockSettingsSection: View {
    @Environment(AppLockCoordinator.self) private var coordinator
    @State private var showPINSetup = false
    @State private var showDisablePINConfirmation = false
    @State private var pinErrorMessage: String?

    var body: some View {
        Section("Security") {
            if coordinator.biometricType != .none {
                Toggle(biometricLabel, isOn: Binding(
                    get: { coordinator.isBiometricEnabled },
                    set: { enabled in
                        if enabled {
                            coordinator.enableBiometrics()
                        } else {
                            coordinator.disableBiometrics()
                        }
                    }
                ))
                .accessibilityIdentifier(AID.AppLock.biometricToggle)
            }

            Toggle("PIN Protection", isOn: Binding(
                get: { coordinator.isPINEnabled },
                set: { enabled in
                    if enabled {
                        showPINSetup = true
                    } else {
                        showDisablePINConfirmation = true
                    }
                }
            ))
            .accessibilityIdentifier(AID.AppLock.pinToggle)

            if coordinator.isPINEnabled {
                Button("Change PIN") {
                    showPINSetup = true
                }
                .accessibilityIdentifier(AID.AppLock.changePINButton)
            }
        }
        .sheet(isPresented: $showPINSetup) {
            PINSetupView(
                mode: coordinator.hasPIN ? .change : .create,
                onSave: { pin in
                    showPINSetup = false
                    do {
                        try coordinator.enablePIN(pin)
                    } catch {
                        pinErrorMessage = error.localizedDescription
                    }
                },
                onCancel: {
                    showPINSetup = false
                }
            )
        }
        .alert(
            "Couldn't Save PIN",
            isPresented: Binding(get: { pinErrorMessage != nil }, set: { if !$0 { pinErrorMessage = nil } }),
            actions: { Button("OK", role: .cancel) {} },
            message: { Text(pinErrorMessage ?? "") }
        )
        .confirmationDialog(
            "Disable PIN Protection?",
            isPresented: $showDisablePINConfirmation,
            titleVisibility: .visible
        ) {
            Button("Disable", role: .destructive) {
                try? coordinator.disablePIN()
            }
            Button("Cancel", role: .cancel) { /* dismisses dialog */ }
        } message: {
            Text("Your PIN will be removed. You can re-enable it at any time.")
        }
    }

    private var biometricLabel: String {
        switch coordinator.biometricType {
        case .faceID: "Face ID"
        case .touchID: "Touch ID"
        case .none: "Biometric"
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
