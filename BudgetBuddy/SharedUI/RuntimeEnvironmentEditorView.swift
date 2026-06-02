import SwiftUI

struct RuntimeEnvironmentEditorView: View {
    @Environment(RootCoordinator.self) private var coordinator
    @State private var model = RuntimeEnvironmentEditorModel()

    let applyButtonTitle: String
    let applyDescription: String

    var body: some View {
        @Bindable var model = model

        Section("Server Configuration") {
            urlField("API Base URL", placeholder: "https://api.example.com", text: $model.apiBaseURL)
            urlField("OIDC Issuer", placeholder: "https://issuer.example.com", text: $model.oidcIssuer)

            if let message = model.errorMessage {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.red)
            } else {
                Text(applyDescription)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Button(applyButtonTitle) {
                Task { await applyOverrides() }
            }
            .disabled(!model.canSave)

            Button("Reset to Defaults", role: .destructive) {
                Task { await resetOverrides() }
            }
        }
        .task {
            model.sync(from: coordinator.dependencies?.runtimeConfig)
        }
        .onChange(of: coordinator.dependencies?.runtimeConfig) { _, newValue in
            model.sync(from: newValue)
        }
    }

    /// A labeled URL field: a persistent caption above a monospaced text field
    /// that middle-truncates long URLs instead of wrapping or hiding the label.
    @ViewBuilder
    private func urlField(_ title: String, placeholder: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField(placeholder, text: text)
                .font(.callout.monospaced())
                .lineLimit(1)
                .truncationMode(.middle)
#if os(iOS)
                .textInputAutocapitalization(.never)
                .keyboardType(.URL)
                .autocorrectionDisabled()
                .textContentType(.URL)
#endif
        }
    }

    private func applyOverrides() async {
        do {
            try await coordinator.applyRuntimeEnvironmentOverrides(
                apiBaseURL: model.apiBaseURL,
                oidcIssuer: model.oidcIssuer
            )
            model.errorMessage = nil
            model.sync(from: coordinator.dependencies?.runtimeConfig)
        } catch {
            model.errorMessage = error.localizedDescription
        }
    }

    private func resetOverrides() async {
        do {
            try await coordinator.resetRuntimeEnvironmentOverrides()
            model.errorMessage = nil
            model.sync(from: coordinator.dependencies?.runtimeConfig)
        } catch {
            model.errorMessage = error.localizedDescription
        }
    }
}

@MainActor
@Observable
private final class RuntimeEnvironmentEditorModel {
    var apiBaseURL = ""
    var oidcIssuer = ""
    var errorMessage: String?

    var canSave: Bool {
        !apiBaseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !oidcIssuer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func sync(from config: AppRuntimeConfig?) {
        guard let config else {
            return
        }
        apiBaseURL = config.apiBaseURL.absoluteString
        oidcIssuer = config.oidcIssuer.absoluteString
    }
}
