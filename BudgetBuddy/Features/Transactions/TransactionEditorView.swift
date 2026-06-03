import BudgetBuddyContracts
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
    @State private var showCustomDatePicker = false
    @State private var showCurrencyPicker = false
    @State private var showCategoryCreation = false
    @State private var isCreatingCategory = false
    @State private var categoryIdBeforeCreation: UUID? = nil
    @FocusState private var isAmountFocused: Bool
    
    private var listRowBackgroundColor: Color {
#if os(iOS)
        Color(.systemGroupedBackground)
#elseif os(macOS)
        Color(nsColor: .windowBackgroundColor)
#endif
    }

    var body: some View {
        NavigationStack {
            Form {
                // 1. Type toggle
                Section {
                    Picker("Type", selection: typeBinding) {
                        ForEach(TransactionType.allCases, id: \.self) { type in
                            Text(type.rawValue.capitalized).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    .accessibilityIdentifier(AID.TransactionEditor.typePicker)
                }

                // 2. Amount + currency — floats over grouped background
                Section {
                    amountEntry
                        .listRowBackground(listRowBackgroundColor)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets())

                    currencyButton
                        .listRowBackground(listRowBackgroundColor)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets())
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
                    TextField("Optional description", text: descriptionBinding, axis: .vertical)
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
                        model.editorDraft.amountMinorUnits = TransactionAmountFormatter.parseMinorUnits(amountText)
                        Task {
                            await model.saveEditor()
                            if model.presentedSheet == nil {
                                dismiss()
                            }
                        }
                    }
                    .disabled(model.isSaving)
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
                let calendar = Calendar.current
                let today = calendar.startOfDay(for: .now)
                let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
                let draftDay = calendar.startOfDay(for: model.editorDraft.date)
                showCustomDatePicker = draftDay != today && draftDay != yesterday
                isAmountFocused = true
            }
        }
    }

    // MARK: - Amount Entry

    // ZStack: animated Text on bottom (contentTransition works on Text),
    // invisible TextField on top (receives focus and keyboard input).
    // .foregroundStyle(.clear) hides the duplicate text while keeping the cursor visible.
    private var amountEntry: some View {
        ZStack {
            Text(amountText.isEmpty ? "0" : amountText)
                .font(.system(size: 56, weight: .bold, design: .monospaced))
                .foregroundStyle(amountText.isEmpty ? .tertiary : .primary)
                .contentTransition(.numericText())
                .animation(.spring(duration: 0.2), value: amountText)
                .allowsHitTesting(false)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .truncationMode(.middle)

            TextField("", text: $amountText)
                .font(.system(size: 56, weight: .bold, design: .monospaced))
                .multilineTextAlignment(.center)
#if os(iOS)
                .keyboardType(.decimalPad)
#endif
                .focused($isAmountFocused)
                .foregroundStyle(.clear)
        }
        .frame(maxWidth: .infinity, minHeight: 80)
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

    // MARK: - Date Quick-Pick

    @ViewBuilder
    private var datePicker: some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!

        VStack(alignment: .leading, spacing: 8) {
            Picker("Date", selection: dateQuickPickBinding(today: today, yesterday: yesterday)) {
                Text("Today").tag("today")
                Text("Yesterday").tag("yesterday")
                Text("Custom").tag("custom")
            }
            .pickerStyle(.segmented)

            if showCustomDatePicker {
                DatePicker("Date", selection: dateBinding, displayedComponents: .date)
                    .datePickerStyle(.compact)
                    .labelsHidden()
            }
        }
        .padding(.vertical, 4)
    }

    private func dateQuickPickBinding(today: Date, yesterday: Date) -> Binding<String> {
        Binding(
            get: {
                guard !showCustomDatePicker else { return "custom" }
                let calendar = Calendar.current
                let draftDay = calendar.startOfDay(for: model.editorDraft.date)
                if draftDay == today { return "today" }
                if draftDay == yesterday { return "yesterday" }
                return "custom"
            },
            set: { tag in
                withAnimation(.easeInOut(duration: 0.2)) {
                    switch tag {
                    case "today":
                        model.editorDraft.date = today
                        showCustomDatePicker = false
                    case "yesterday":
                        model.editorDraft.date = yesterday
                        showCustomDatePicker = false
                    default:
                        showCustomDatePicker = true
                    }
                }
            }
        )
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

    private var typeBinding: Binding<TransactionType> {
        Binding(
            get: { model.editorDraft.type },
            set: { model.editorDraft.type = $0 }
        )
    }

    private var dateBinding: Binding<Date> {
        Binding(
            get: { model.editorDraft.date },
            set: { model.editorDraft.date = $0 }
        )
    }

    private var descriptionBinding: Binding<String> {
        Binding(
            get: { model.editorDraft.description },
            set: { model.editorDraft.description = $0 }
        )
    }
}

// MARK: - New Category Sheet

private struct NewCategorySheet: View {
    let model: TransactionsFeatureModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: Binding(
                        get: { model.newCategoryName },
                        set: { model.newCategoryName = $0 }
                    ))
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
