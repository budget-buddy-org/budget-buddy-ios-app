import SwiftUI

public extension View {
    /// Presents a transient, non-blocking error **toast** for a *background* failure that left
    /// usable data on screen — e.g. a pull-to-refresh or pagination request that failed while the
    /// previously loaded content is still valid.
    ///
    /// The toast slides up from the bottom over the content, announces itself to VoiceOver,
    /// auto-dismisses after `dismissAfter` seconds, and (when `onRetry` is supplied) offers a
    /// retry button. It never blocks interaction with the data underneath — that's the point: a
    /// transient hiccup degrades gracefully instead of taking over the screen.
    ///
    /// For discrete action failures (save/delete) prefer ``errorAlert(_:message:retryTitle:onRetry:)``;
    /// for live field validation, keep the message inline next to the field.
    ///
    /// - Parameters:
    ///   - message: The error text. A non-nil value shows the toast; dismissing (auto, tap, or
    ///     retry) sets it back to `nil`.
    ///   - retryTitle: Label for the retry button (only shown when `onRetry` is non-nil).
    ///   - onRetry: When provided, adds a retry button that runs this before dismissing.
    ///   - dismissAfter: Seconds the toast stays on screen before auto-dismissing.
    func errorToast(
        message: Binding<String?>,
        retryTitle: LocalizedStringKey = "Retry",
        onRetry: (() -> Void)? = nil,
        dismissAfter seconds: Double = 5
    ) -> some View {
        modifier(ErrorToastModifier(message: message, retryTitle: retryTitle, onRetry: onRetry, dismissAfter: seconds))
    }
}

private struct ErrorToastModifier: ViewModifier {
    @Binding var message: String?
    let retryTitle: LocalizedStringKey
    let onRetry: (() -> Void)?
    let dismissAfter: Double

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let message {
                    ErrorToastView(
                        message: message,
                        retryTitle: onRetry == nil ? nil : retryTitle,
                        onRetry: {
                            onRetry?()
                            dismiss()
                        },
                        onDismiss: dismiss
                    )
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    // Re-armed whenever the message changes, so a fresh failure resets the timer.
                    .task(id: message) {
                        try? await Task.sleep(for: .seconds(dismissAfter))
                        dismiss()
                    }
                }
            }
            .animation(.snappy, value: message)
    }

    private func dismiss() { message = nil }
}

private struct ErrorToastView: View {
    let message: String
    let retryTitle: LocalizedStringKey?
    let onRetry: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark")
                .foregroundStyle(.orange)
                .imageScale(.large)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .lineLimit(2)

            Spacer(minLength: 8)

            if let retryTitle {
                Button(retryTitle, action: onRetry)
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.borderless)
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(.separator, lineWidth: 0.5)
        )
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        // Tapping anywhere off the retry button dismisses, matching the system's transient banners.
        .contentShape(Rectangle())
        .onTapGesture(perform: onDismiss)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
        .onAppear {
            // Toasts auto-dismiss, so VoiceOver users would otherwise miss them — announce on show.
            AccessibilityNotification.Announcement(message).post()
        }
    }
}
