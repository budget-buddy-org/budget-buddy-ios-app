import SwiftUI

public extension View {
    /// Presents the app's standard error alert for a **discrete, user-initiated action that
    /// failed** — saving, deleting, or creating something the user just tapped.
    ///
    /// A centered alert is the native, unmissable way to report that an action didn't happen.
    /// Use it instead of a buried inline message so the user can't tap "Save", see nothing, and
    /// miss the reason. For *background* refresh/pagination failures that leave usable data on
    /// screen, prefer ``errorToast(message:retryTitle:onRetry:dismissAfter:)``; for live field
    /// validation, keep the message inline next to the field.
    ///
    /// - Parameters:
    ///   - title: Alert title. Defaults to a generic failure title.
    ///   - message: The error text. A non-nil value presents the alert; the dismiss buttons set
    ///     it back to `nil`. Drive this from the feature model's action-error string (the `set:`
    ///     side of a custom binding is where the model clears it).
    ///   - retryTitle: Label for the optional retry button.
    ///   - onRetry: When provided, adds a button that runs this before the alert dismisses.
    func errorAlert(
        _ title: LocalizedStringKey = "Something Went Wrong",
        message: Binding<String?>,
        retryTitle: LocalizedStringKey = "Try Again",
        onRetry: (() -> Void)? = nil
    ) -> some View {
        let isPresented = Binding(
            get: { message.wrappedValue != nil },
            set: { presented in if !presented { message.wrappedValue = nil } }
        )
        return alert(title, isPresented: isPresented, presenting: message.wrappedValue) { _ in
            if let onRetry {
                Button(retryTitle, action: onRetry)
            }
            Button("OK", role: .cancel) { /* alert dismissal is handled by the role */ }
        } message: { detail in
            Text(detail)
        }
    }
}
