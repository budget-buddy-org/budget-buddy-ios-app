import SwiftUI

struct CategoryEditorView: View {
    let model: CategoriesFeatureModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Category name", text: nameBinding)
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
                }
            }
            .overlay {
                if model.isSaving {
                    ProgressView()
                }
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
            get: { model.editorDraft },
            set: { model.editorDraft = $0 }
        )
    }
}

#Preview {
    CategoryEditorView(model: CategoriesFeatureModel(repository: MockCategoriesRepository()))
}
