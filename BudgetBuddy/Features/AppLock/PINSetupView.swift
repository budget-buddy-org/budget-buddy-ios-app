import SwiftUI

struct PINSetupView: View {
    enum Mode {
        case create
        case change
    }

    let mode: Mode
    let onSave: (String) -> Void
    let onCancel: () -> Void

    private enum Step { case verifyOld, enterNew, confirm }

    @State private var step: Step
    @State private var newPIN: String = ""
    @State private var errorMessage: String?
    @State private var pinViewID = UUID()

    @Environment(AppLockCoordinator.self) private var coordinator

    init(mode: Mode, onSave: @escaping (String) -> Void, onCancel: @escaping () -> Void) {
        self.mode = mode
        self.onSave = onSave
        self.onCancel = onCancel
        _step = State(initialValue: mode == .change ? .verifyOld : .enterNew)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                Spacer()

                VStack(spacing: 8) {
                    Text(stepTitle)
                        .font(.title2)
                        .fontWeight(.semibold)
                    Text(stepSubtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal)

                if let error = errorMessage {
                    Text(error)
                        .font(.callout)
                        .foregroundStyle(.red)
                        .transition(.opacity)
                }

                PINEntryView(onComplete: handleEntry)
                    .id(pinViewID)

                Spacer()
            }
            .animation(.default, value: errorMessage)
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
            }
        }
    }

    private var navigationTitle: String {
        mode == .create ? "Set PIN" : "Change PIN"
    }

    private var stepTitle: String {
        switch step {
        case .verifyOld: "Enter Current PIN"
        case .enterNew: "Enter New PIN"
        case .confirm: "Confirm New PIN"
        }
    }

    private var stepSubtitle: String {
        switch step {
        case .verifyOld: "Verify your current PIN before setting a new one."
        case .enterNew: "Choose a \(PINEntryView.pinLength)-digit PIN."
        case .confirm: "Re-enter your new PIN to confirm."
        }
    }

    private func handleEntry(_ pin: String) {
        errorMessage = nil
        switch step {
        case .verifyOld:
            do {
                let valid = try coordinator.pinStore.validatePIN(pin)
                if valid {
                    step = .enterNew
                } else {
                    errorMessage = "Incorrect PIN. Try again."
                    refreshPINView()
                }
            } catch PINStoreError.tooManyAttempts(let until) {
                let minutes = max(1, Int(ceil(until.timeIntervalSinceNow / 60)))
                errorMessage = "Too many attempts. Try again in \(minutes) min."
                refreshPINView()
            } catch {
                errorMessage = error.localizedDescription
                refreshPINView()
            }
        case .enterNew:
            newPIN = pin
            step = .confirm
        case .confirm:
            if pin == newPIN {
                onSave(newPIN)
            } else {
                errorMessage = "PINs don't match. Try again."
                newPIN = ""
                step = .enterNew
                refreshPINView()
            }
        }
    }

    private func refreshPINView() {
        pinViewID = UUID()
    }
}

#Preview {
    PINSetupView(mode: .create, onSave: { _ in }, onCancel: {})
        .environment(AppLockCoordinator())
}
