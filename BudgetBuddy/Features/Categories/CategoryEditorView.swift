import BudgetBuddyShared
import BudgetBuddyContracts
import BudgetBuddySharedUI
import SwiftUI

struct CategoryEditorView: View {
    let model: CategoriesFeatureModel
    @Environment(\.dismiss) private var dismiss

    @State private var budgetText = ""

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Category name", text: $model.editorDraft.name)
                        .accessibilityIdentifier(AID.CategoryEditor.nameField)
                    if let nameValidationMessage {
                        Label(nameValidationMessage, systemImage: "exclamationmark.triangle")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                }

                Section("Monthly Budget") {
                    TextField("Optional budget", text: $budgetText)
                        .accessibilityIdentifier(AID.CategoryEditor.budgetField)
                        .onChange(of: budgetText) { _, new in
                            model.editorDraft.monthlyBudget = TransactionAmountFormatter.parseMinorUnits(new)
                        }
#if os(iOS)
                        .keyboardType(.decimalPad)
#endif
                    if let budgetValidationMessage {
                        Label(budgetValidationMessage, systemImage: "exclamationmark.triangle")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                }

                // Save failures surface as an alert (see `.errorAlert`); the inline name/budget
                // labels above are live field validation and stay put.
            }
            .navigationTitle(title)
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#elseif os(macOS)
            .formStyle(.grouped)
#endif
            .toolbar {
                cancelToolbarItem {
                    model.dismissSheet()
                    dismiss()
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button(saveButtonTitle) {
                        Task {
                            await model.saveEditor()
                            if model.presentedSheet == nil {
                                dismiss()
                            }
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    // `budgetValidationMessage` is load-bearing alongside `canSaveCategory`:
                    // non-numeric budget text parses to a nil `monthlyBudget`, which produces
                    // no `budgetValidationError`, so `canSaveCategory` alone would let invalid
                    // input through. The local check guards that parse-failure case.
                    .disabled(model.isSaving || !model.canSaveCategory || budgetValidationMessage != nil || !model.hasEditorChanges)
                    .accessibilityIdentifier(AID.CategoryEditor.saveButton)
                }
            }
            .overlay {
                if model.isSaving {
                    ProgressView()
                }
            }
            .onAppear {
                budgetText = TransactionAmountFormatter.editableString(
                    fromMinorUnits: model.editorDraft.monthlyBudget
                )
            }
            // A failed save is a discrete action — report it via an alert over the editor.
            .errorAlert(message: Binding(
                get: { model.editorErrorMessage },
                set: { if $0 == nil { model.dismissEditorError() } }
            ))
        }
    }

    /// Inline name error, shown only once the user has typed (so it doesn't nag while empty).
    private var nameValidationMessage: String? {
        guard !model.trimmedCategoryName.isEmpty else { return nil }
        return model.nameValidationError
    }

    /// Inline budget error. A non-empty field that fails to parse means non-numeric or
    /// out-of-Int64-range input — surfaced so the entry isn't silently dropped.
    private var budgetValidationMessage: String? {
        guard !budgetText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        guard model.editorDraft.monthlyBudget != nil else { return "Enter a valid budget amount." }
        return model.budgetValidationError
    }

    private var title: String {
        switch model.editorMode {
        case .create: "Add Category"
        case .edit: "Edit Category"
        }
    }

    private var saveButtonTitle: String {
        switch model.editorMode {
        case .create: "Create"
        case .edit: "Save"
        }
    }
}

#Preview {
    CategoryEditorView(model: CategoriesFeatureModel(store: CategoryStore(repository: MockCategoriesRepository())))
}
