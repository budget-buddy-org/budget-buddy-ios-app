import SwiftUI

struct AppLockView: View {
    @Environment(AppLockCoordinator.self) private var coordinator

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.regularMaterial)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                VStack(spacing: 16) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 52, weight: .light))
                        .foregroundStyle(.secondary)
                    Text("BudgetBuddy")
                        .font(.title2)
                        .fontWeight(.semibold)
                    if coordinator.unlockFailed {
                        Text("Authentication failed. Tap below to try again.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 40)
                            .transition(.opacity)
                    }
                }

                Spacer()

                Button {
                    Task { await coordinator.tryBiometricAuth() }
                } label: {
                    Label(unlockTitle, systemImage: unlockIcon)
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 12))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 40)
                .padding(.bottom, 56)
                .accessibilityIdentifier(AID.AppLock.unlockButton)
            }
        }
        .transition(.opacity)
        .animation(.default, value: coordinator.unlockFailed)
        .task {
            await coordinator.tryBiometricAuth()
        }
    }

    private var unlockTitle: String {
        switch coordinator.biometricType {
        case .faceID: "Unlock with Face ID"
        case .touchID: "Unlock with Touch ID"
        case .none: "Unlock"
        }
    }

    private var unlockIcon: String {
        switch coordinator.biometricType {
        case .faceID: "faceid"
        case .touchID: "touchid"
        case .none: "lock.open.fill"
        }
    }
}

#Preview {
    AppLockView()
        .environment(AppLockCoordinator())
}
