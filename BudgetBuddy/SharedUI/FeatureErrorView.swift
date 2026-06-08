import SwiftUI

/// Full-screen load-failure state shown when a feature has **no data** to fall
/// back on. Transport failures (server unreachable) get a distinct icon, title,
/// and recovery hint; everything else surfaces the error's own message.
///
/// Replaces the per-feature copies of this `ContentUnavailableView` on the
/// Dashboard, Charts, Transactions, and Categories screens so they stay in sync.
struct FeatureErrorView: View {
    /// Non-transport failure title, e.g. `"Couldn’t Load Dashboard"`.
    let title: LocalizedStringKey
    let appError: AppError
    let retry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label(
                appError.isTransport ? "Service Unavailable" : title,
                systemImage: appError.isTransport ? "exclamationmark.icloud" : "exclamationmark.triangle"
            )
        } description: {
            Text(appError.isTransport
                ? "The server couldn’t be reached. Check your connection and try again."
                : appError.localizedDescription)
        } actions: {
            Button("Retry", action: retry)
        }
    }
}

/// Compact inline error shown inside a populated `List` when a refresh fails but
/// existing data is still on screen — so a transient hiccup degrades gracefully
/// instead of replacing the content with ``FeatureErrorView``.
///
/// Intended to be placed in its own `Section` at the top of the list.
struct InlineErrorBanner: View {
    let appError: AppError

    var body: some View {
        Label(
            appError.isTransport ? "Service Unavailable" : appError.localizedDescription,
            systemImage: appError.isTransport ? "exclamationmark.icloud" : "exclamationmark.triangle"
        )
        .foregroundStyle(.orange)
    }
}
