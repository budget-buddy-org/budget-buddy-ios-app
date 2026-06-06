import BudgetBuddyContracts
import BudgetBuddyShared
import BudgetBuddySharedUI
import SwiftUI

struct TransactionEditorView: View {
    private enum CategorySelection: Hashable {
        case none
        case category(UUID)
        case createNew
    }

    let model: TransactionsFeatureModel
    @Environment(\.dismiss) private var dismiss

    @State private var amountText = ""
    @State private var showCurrencyPicker = false
    @State private var showCategoryCreation = false
    @State private var isCreatingCategory = false
    @State private var categoryIdBeforeCreation: UUID? = nil
    @FocusState private var isAmountFocused: Bool
    @ScaledMetric(relativeTo: .largeTitle) private var amountFontSize: CGFloat = 56

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                // 1. Type toggle
                Section {
                    Picker("Type", selection: $model.editorDraft.type) {
                        ForEach(TransactionType.allCases, id: \.self) { type in
                            Text(type.rawValue.capitalized).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    .accessibilityIdentifier(AID.TransactionEditor.typePicker)
                }

                // 2. Amount + currency
                Section {
                    amountEntry
                        .listRowSeparator(.hidden)
                    currencyButton
                        .listRowSeparator(.hidden)
                    if let amountValidationMessage {
                        Label(amountValidationMessage, systemImage: "exclamationmark.triangle")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                            .listRowSeparator(.hidden)
                    }
                }

                // 3. Details
                Section("Details") {
                    Picker("Category", selection: categoryPickerBinding) {
                        Text("None").tag(CategorySelection.none)
                        ForEach(model.categories) { category in
                            Text(category.name).tag(CategorySelection.category(category.id))
                        }
                        Text("Create Category").tag(CategorySelection.createNew)
                    }
                    .accessibilityIdentifier(AID.TransactionEditor.categoryPicker)

                    if isCreatingCategory {
                        Button("Add Category") {
                            categoryIdBeforeCreation = model.editorDraft.categoryId
                            showCategoryCreation = true
                        }
                    }

                    datePicker
                }

                // 4. Note
                Section("Note") {
                    TextField("Optional description", text: $model.editorDraft.description, axis: .vertical)
                        .lineLimit(3...6)
#if os(iOS)
                        .textInputAutocapitalization(.sentences)
#endif
                        .autocorrectionDisabled(false)
                }

                if let message = model.categoriesErrorMessage {
                    Section {
                        Label(message, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }
                }

                if let message = model.editorErrorMessage {
                    Section {
                        Label(message, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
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
                    .disabled(model.isSaving || !model.canSaveTransaction || !model.hasEditorChanges)
                    .accessibilityIdentifier(AID.TransactionEditor.saveButton)
                }
            }
            .overlay {
                if model.isSaving { ProgressView() }
            }
            .sheet(isPresented: $showCurrencyPicker) {
                CurrencyList(
                    preselectedCurrency: Currency.find(code: model.editorDraft.currency),
                    onSelection: { model.editorDraft.currency = $0.code }
                )
            }
            .sheet(isPresented: $showCategoryCreation, onDismiss: {
                if model.editorDraft.categoryId != categoryIdBeforeCreation {
                    isCreatingCategory = false
                }
            }) {
                NewCategorySheet(model: model)
            }
            .onAppear {
                if model.editorDraft.currency.isEmpty {
                    model.editorDraft.currency = "USD"
                }
                amountText = TransactionAmountFormatter.editableString(
                    fromMinorUnits: model.editorDraft.amountMinorUnits
                )
                isAmountFocused = true
            }
        }
    }

    // MARK: - Amount Entry

    private var amountEntry: some View {
        // No built-in placeholder: a centered, empty, focused field draws the placeholder
        // glyph *and* the caret at once, leaving a stray blue bar beside a gray "0". Instead
        // the focused-empty state shows only the caret, and we render the dimmed "0"
        // ourselves when the field is empty and unfocused.
        TextField("", text: $amountText)
            .font(.system(size: amountFontSize, weight: .bold, design: .rounded))
            .multilineTextAlignment(.center)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
#if os(iOS)
            .keyboardType(.decimalPad)
#endif
            .focused($isAmountFocused)
            .frame(maxWidth: .infinity, minHeight: 80)
            .overlay {
                if amountText.isEmpty && !isAmountFocused {
                    Text("0")
                        .font(.system(size: amountFontSize, weight: .bold, design: .rounded))
                        .foregroundStyle(.tertiary)
                        .allowsHitTesting(false)
                }
            }
            .accessibilityLabel("Amount")
            .accessibilityIdentifier(AID.TransactionEditor.amountField)
            .onChange(of: amountText) { _, newValue in
                model.editorDraft.amountMinorUnits = TransactionAmountFormatter.parseMinorUnits(newValue)
            }
    }

    /// Inline amount error, surfaced only once the user has typed something so the
    /// field doesn't nag while empty. `nil` parse means non-numeric or out-of-Int64-range.
    private var amountValidationMessage: String? {
        guard !amountText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        guard let amount = model.editorDraft.amountMinorUnits else {
            return "Enter a valid amount."
        }
        return SchemaValidation.error(
            for: amount,
            against: TransactionWrite.amountRule,
            label: "Amount",
            format: { TransactionAmountFormatter.decimalString(fromMinorUnits: $0) }
        )
    }

    // MARK: - Currency Button

    private var currencyButton: some View {
        HStack {
            Spacer()
            Button {
                showCurrencyPicker = true
            } label: {
                HStack(spacing: 4) {
                    Text(model.editorDraft.currency)
                        .font(.subheadline.weight(.semibold))
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                }
            }
            .buttonStyle(.bordered)
            Spacer()
        }
        .padding(.bottom, 8)
    }

    // MARK: - Date

    private var datePicker: some View {
        @Bindable var model = model
        return DatePicker("Date", selection: $model.editorDraft.date, displayedComponents: .date)
    }

    // MARK: - Helpers

    private var title: String {
        switch model.editorMode {
        case .create: "Add Transaction"
        case .edit: "Edit Transaction"
        }
    }

    private var saveButtonTitle: String {
        switch model.editorMode {
        case .create: "Create"
        case .edit: "Save"
        }
    }

    private var categoryPickerBinding: Binding<CategorySelection> {
        Binding(
            get: {
                if isCreatingCategory { return .createNew }
                guard let id = model.editorDraft.categoryId else { return .none }
                return .category(id)
            },
            set: { selection in
                switch selection {
                case .none:
                    model.editorDraft.categoryId = nil
                    isCreatingCategory = false
                case .category(let id):
                    model.editorDraft.categoryId = id
                    isCreatingCategory = false
                case .createNew:
                    isCreatingCategory = true
                }
            }
        )
    }

}

// MARK: - New Category Sheet

private struct NewCategorySheet: View {
    let model: TransactionsFeatureModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var model = model
        return NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $model.newCategoryName)
#if os(iOS)
                    .textInputAutocapitalization(.words)
#endif
                }

                if let error = model.categoryCreationErrorMessage {
                    Section {
                        Label(error, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }
                }
            }
            .navigationTitle("New Category")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#elseif os(macOS)
            .formStyle(.grouped)
#endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        model.newCategoryName = ""
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        Task {
                            await model.createCategory()
                            if model.categoryCreationErrorMessage == nil {
                                dismiss()
                            }
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(
                        model.newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            || model.isSavingCategory
                    )
                }
            }
            .overlay {
                if model.isSavingCategory { ProgressView() }
            }
        }
    }
}

#Preview {
    TransactionEditorView(model: TransactionsFeatureModel(
        transactionsRepository: MockTransactionsRepository(),
        categoriesRepository: MockCategoriesRepository()
    ))
}
