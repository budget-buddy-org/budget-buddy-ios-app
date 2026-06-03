import SwiftUI

struct CategoryEditorView: View {
    let model: CategoriesFeatureModel
    @Environment(\.dismiss) private var dismiss

    @State private var budgetText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Category name", text: nameBinding)
                        .accessibilityIdentifier(AID.CategoryEditor.nameField)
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
                }

                if let editorErrorMessage = model.editorErrorMessage {
                    Section {
                        Label(editorErrorMessage, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }
                }
            }
            .navigationTitle(title)
#if os(macOS)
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
                    .disabled(model.isSaving)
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

    private var nameBinding: Binding<String> {
        Binding(
            get: { model.editorDraft.name },
            set: { model.editorDraft.name = $0 }
        )
    }
}

#Preview {
    CategoryEditorView(model: CategoriesFeatureModel(repository: MockCategoriesRepository()))
}
