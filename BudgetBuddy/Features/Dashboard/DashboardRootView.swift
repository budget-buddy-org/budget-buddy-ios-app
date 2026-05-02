import SwiftUI

struct DashboardRootView: View {
    @Environment(RootCoordinator.self) private var coordinator

    var body: some View {
        FeaturePlaceholderView(
            title: "Dashboard",
            message: "Phase 1 uses the dashboard as an authenticated diagnostics surface while feature work is still pending."
        ) {
            diagnosticsRow(title: "Categories", state: coordinator.categoriesDiagnostics)
            diagnosticsRow(title: "Transactions", state: coordinator.transactionsDiagnostics)

            Button("Run Authenticated Diagnostics") {
                Task {
                    await coordinator.runDiagnostics()
                }
            }
            .buttonStyle(.borderedProminent)
        }
    }

    @ViewBuilder
    private func diagnosticsRow(title: String, state: RootCoordinator.DiagnosticsState) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)

            switch state {
            case .idle:
                Text("Not yet checked.")
                    .foregroundStyle(.secondary)
            case .loading:
                ProgressView("Checking…")
            case .success(let summary):
                Label(summary, systemImage: "checkmark.circle")
                    .foregroundStyle(.green)
            case .failure(let message):
                Label(message, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
            }
        }
    }
}
