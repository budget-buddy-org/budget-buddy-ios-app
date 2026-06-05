import BudgetBuddyContracts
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

                if let editorErrorMessage = model.editorErrorMessage {
                    Section {
                        Label(editorErrorMessage, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }
                }
            }
            .navigationTitle(title)
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#elseif os(macOS)
            .formStyle(.grouped)
#endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        model.dismissSheet()
                        dismiss()
                    }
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
                    .disabled(model.isSaving || !model.canSaveCategory || budgetValidationMessage != nil)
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
        }
    }

    /// Inline name error, shown only once the user has typed (so it doesn't nag while empty).
    private var nameValidationMessage: String? {
        guard !model.trimmedCategoryName.isEmpty else { return nil }
        return SchemaValidation.error(for: model.trimmedCategoryName, against: CategoryWrite.nameRule, label: "Name")
    }

    /// Inline budget error. A non-empty field that fails to parse means non-numeric or
    /// out-of-Int64-range input — surfaced so the entry isn't silently dropped.
    private var budgetValidationMessage: String? {
        guard !budgetText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        guard let budget = model.editorDraft.monthlyBudget else {
            return "Enter a valid budget amount."
        }
        return SchemaValidation.error(
            for: budget,
            against: CategoryWrite.monthlyBudgetRule,
            label: "Budget",
            format: { TransactionAmountFormatter.decimalString(fromMinorUnits: $0) }
        )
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
    CategoryEditorView(model: CategoriesFeatureModel(repository: MockCategoriesRepository()))
}
