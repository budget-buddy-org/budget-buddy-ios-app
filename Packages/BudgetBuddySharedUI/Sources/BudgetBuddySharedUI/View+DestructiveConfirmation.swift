import SwiftUI

public extension View {
    /// Presents the app's standard destructive-confirmation alert.
    ///
    /// Centralizes delete and other irreversible confirmations so every surface
    /// shows the same native iOS alert — a question-form title, an explanatory
    /// message, a destructive confirm button, and Cancel — rather than a mix of
    /// bottom action sheets and bespoke alerts. A centered alert is the native
    /// pattern for a decision the user must make before an irreversible action,
    /// and keeps deletion confirmations consistent across the app.
    ///
    /// - Parameters:
    ///   - title: Title, phrased as a question (e.g. "Delete this transaction?").
    ///   - isPresented: Drives presentation. Set back to `false` to dismiss; the
    ///     `set:` side of a custom binding is where list models clear their
    ///     pending-delete identifier.
    ///   - confirmTitle: Label for the destructive button. Defaults to "Delete".
    ///   - message: Explanatory text under the title (e.g. an irreversibility warning).
    ///   - onConfirm: Runs synchronously when the destructive button is tapped,
    ///     before `isPresented` flips to `false`. Capture any identifiers you need
    ///     here so a binding-driven cancel can't race you.
    func destructiveConfirmation(
        _ title: LocalizedStringKey,
        isPresented: Binding<Bool>,
        confirmTitle: LocalizedStringKey = "Delete",
        message: LocalizedStringKey,
        onConfirm: @escaping () -> Void
    ) -> some View {
        alert(title, isPresented: isPresented) {
            Button(confirmTitle, role: .destructive, action: onConfirm)
            Button("Cancel", role: .cancel) { /* alert dismissal is handled by the role */ }
        } message: {
            Text(message)
        }
    }
}
