import SwiftUI

extension View {
    /// Attaches the transaction editor sheet and the delete confirmation dialog driven by
    /// `model`. Shared by the Transactions screen and the search surface so both offer
    /// identical edit/delete behavior on a row.
    func transactionEditorAndDeletion(model: TransactionsFeatureModel) -> some View {
        modifier(TransactionActionsModifier(model: model))
    }
}

private struct TransactionActionsModifier: ViewModifier {
    let model: TransactionsFeatureModel

    func body(content: Content) -> some View {
        content
            .sheet(item: editorSheetBinding) { _ in
                TransactionEditorView(model: model)
            }
            .confirmationDialog(
                "Delete this transaction?",
                isPresented: deleteDialogBinding,
                titleVisibility: .visible,
                actions: {
                    Button("Delete", role: .destructive) {
                        // Capture the ID synchronously here — the binding setter fires
                        // after this action, so cancelDelete() can't race us.
                        if let id = model.deleteConfirmationID {
                            Task { await model.confirmDelete(transactionID: id) }
                        }
                    }
                    Button("Cancel", role: .cancel) {
                        // no-op: a .cancel button only needs to dismiss the dialog
                    }
                },
                message: {
                    Text("This action cannot be undone.")
                }
            )
    }

    /// Only the editor cases of the model's sheet enum drive this binding; the filters
    /// sheet is presented separately by the Transactions screen.
    private var editorSheetBinding: Binding<TransactionsFeatureModel.Sheet?> {
        Binding(
            get: {
                if case .editor = model.presentedSheet { return model.presentedSheet }
                return nil
            },
            set: { _ in model.dismissSheet() }
        )
    }

    private var deleteDialogBinding: Binding<Bool> {
        Binding(
            get: { model.deleteConfirmationID != nil },
            set: { isPresented in
                if !isPresented { model.cancelDelete() }
            }
        )
    }
}
