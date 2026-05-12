import SwiftUI

struct SignInPlaceholderView: View {
    @Environment(RootCoordinator.self) private var coordinator

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Budget Buddy")
                        .font(.largeTitle.weight(.semibold))

                    Text(statusMessage)
                        .font(.body)
                        .foregroundStyle(.secondary)

                    if let dependencies = coordinator.dependencies {
                        VStack(alignment: .leading, spacing: 8) {
                            Label(dependencies.runtimeConfig.apiBaseURL.absoluteString, systemImage: "network")
                            Label(dependencies.runtimeConfig.oidcIssuer.absoluteString, systemImage: "lock.shield")
                            Label(dependencies.runtimeConfig.oidcClientID, systemImage: "person.text.rectangle")
                        }
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    }

                    Button(buttonTitle) {
                        Task {
                            await coordinator.signIn()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(coordinator.sessionState == .signingIn)

                    #if DEBUG
                    Button("Explore Demo") {
                        coordinator.enterDemo()
                    }
                    .buttonStyle(.bordered)
                    .tint(.secondary)
                    #endif
                }
            }
            .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16))

            RuntimeEnvironmentEditorView(
                applyButtonTitle: "Apply Server URLs",
                applyDescription: "Enter full URLs for the API and OIDC issuer. Applying changes resets any current session."
            )
        }
#if os(iOS)
        .listStyle(.insetGrouped)
#else
        .listStyle(.inset)
#endif
        .frame(maxWidth: 520, alignment: .leading)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var statusMessage: String {
        switch coordinator.sessionState {
        case .signedOut:
            "Sign in with the configured OpenID Connect provider to unlock authenticated categories and transactions checks."
        case .signingIn:
            "Waiting for the identity provider to complete sign-in."
        case .authenticated:
            "Signed in."
        case .sessionExpired:
            "Your previous session expired. Sign in again to continue."
        case .demo:
            ""
        }
    }

    private var buttonTitle: String {
        switch coordinator.sessionState {
        case .signedOut:
            "Sign In"
        case .signingIn:
            "Signing In..."
        case .authenticated:
            "Signed In"
        case .sessionExpired:
            "Sign In Again"
        case .demo:
            ""
        }
    }
}

#Preview("Sign In") {
    SignInPlaceholderView()
        .environment(RootCoordinator())
}
