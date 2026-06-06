import SwiftUI

struct AppLockView: View {
    @Environment(AppLockCoordinator.self) private var coordinator
    @State private var pinErrorCount = 0

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.regularMaterial)
                .ignoresSafeArea()

            if coordinator.showPINEntry {
                pinUnlockView
            } else {
                biometricUnlockView
            }
        }
        .transition(.opacity)
        .task {
            await coordinator.tryBiometricAuth()
        }
    }

    // MARK: - Biometric view

    private var biometricUnlockView: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 16) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 52, weight: .light))
                    .foregroundStyle(.secondary)
                Text("BudgetBuddy")
                    .font(.title2)
                    .fontWeight(.semibold)
            }

            Spacer()

            VStack(spacing: 16) {
                if coordinator.canUseBiometrics {
                    Button {
                        Task { await coordinator.tryBiometricAuth() }
                    } label: {
                        Label(biometricButtonTitle, systemImage: biometricSystemImage)
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 12))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 40)
                    .accessibilityIdentifier(AID.AppLock.biometricButton)
                }

                if coordinator.isPINEnabled {
                    Button("Use PIN") {
                        coordinator.showPINEntryScreen()
                    }
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier(AID.AppLock.usePINButton)
                }
            }
            .padding(.bottom, 56)
        }
    }

    // MARK: - PIN view

    private var pinUnlockView: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 8) {
                Text("Enter PIN")
                    .font(.title2)
                    .fontWeight(.semibold)

                if let lockoutUntil = coordinator.lockoutUntil {
                    LockoutCountdownView(until: lockoutUntil)
                } else if let error = coordinator.pinError {
                    Text(error)
                        .font(.callout)
                        .foregroundStyle(.red)
                        .transition(.opacity)
                }
            }

            Spacer()

            PINEntryView(onComplete: { pin in
                coordinator.submitPIN(pin)
                if coordinator.pinError != nil || coordinator.lockoutUntil != nil {
                    pinErrorCount += 1
                }
            }, errorTrigger: pinErrorCount)

            Spacer()

            if coordinator.canUseBiometrics {
                Button {
                    coordinator.showBiometricView()
                    Task { await coordinator.tryBiometricAuth() }
                } label: {
                    Label(biometricButtonTitle, systemImage: biometricSystemImage)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .padding(.bottom, 40)
                .accessibilityIdentifier(AID.AppLock.useBiometricButton)
            }
        }
        .animation(.default, value: coordinator.pinError)
        .animation(.default, value: coordinator.lockoutUntil)
    }

    private var biometricButtonTitle: String {
        coordinator.biometricType == .faceID ? "Unlock with Face ID" : "Unlock with Touch ID"
    }

    private var biometricSystemImage: String {
        coordinator.biometricType == .faceID ? "faceid" : "touchid"
    }
}

private struct LockoutCountdownView: View {
    let until: Date
    @State private var remaining: Int = 0

    var body: some View {
        Group {
            if remaining > 0 {
                Text("Too many attempts. Try again in \(remaining)s")
                    .font(.callout)
                    .foregroundStyle(.orange)
            }
        }
        .task {
            while Date() < until {
                remaining = max(0, Int(ceil(until.timeIntervalSinceNow)))
                try? await Task.sleep(for: .seconds(1))
            }
            remaining = 0
        }
    }
}

#Preview {
    AppLockView()
        .environment(AppLockCoordinator())
}
