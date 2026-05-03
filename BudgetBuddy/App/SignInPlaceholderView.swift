import SwiftUI

struct SignInPlaceholderView: View {
    @Environment(RootCoordinator.self) private var coordinator

    var body: some View {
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
        }
        .frame(maxWidth: 480, alignment: .leading)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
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
        }
    }
}

#Preview("Sign In") {
    SignInPlaceholderView()
        .environment(RootCoordinator())
}
