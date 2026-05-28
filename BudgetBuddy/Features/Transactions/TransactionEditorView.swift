import BudgetBuddyContracts
import SwiftUI

struct TransactionEditorView: View {
    let model: TransactionsFeatureModel
    @Environment(\.dismiss) private var dismiss

    @State private var amountText = ""
    @State private var showCustomDatePicker = false

    var body: some View {
        NavigationStack {
            Form {
                // Type toggle — prominent segmented control at the top
                Section {
                    Picker("Type", selection: typeBinding) {
                        ForEach(TransactionType.allCases, id: \.self) { type in
                            Text(type.rawValue.capitalized).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                }

                Section("Details") {
                    Picker("Category", selection: categoryBinding) {
                        Text("Select Category").tag(UUID?.none)
                        ForEach(model.categories) { category in
                            Text(category.name).tag(UUID?.some(category.id))
                        }
                    }

                    TextField("Amount", text: $amountText)
#if os(iOS)
                        .keyboardType(.decimalPad)
#endif

                    TextField("Currency", text: currencyBinding)
#if os(iOS)
                        .textInputAutocapitalization(.characters)
#endif

                    // Date quick-pick: Today / Yesterday / Custom
                    datePicker
                }

                Section("Note") {
                    TextField("Optional description", text: descriptionBinding, axis: .vertical)
                        .lineLimit(3...6)
                        .textInputAutocapitalization(.sentences)
                        .autocorrectionDisabled(false)
                }

                if let categoriesErrorMessage = model.categoriesErrorMessage {
                    Section {
                        Label(categoriesErrorMessage, systemImage: "exclamationmark.triangle")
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
                        model.editorDraft.amountMinorUnits = TransactionAmountFormatter.parseMinorUnits(amountText)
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
            .onAppear {
                if model.editorDraft.currency.isEmpty {
                    model.editorDraft.currency = "USD"
                }
                amountText = TransactionAmountFormatter.editableString(
                    fromMinorUnits: model.editorDraft.amountMinorUnits,
                    currencyCode: model.editorDraft.currency
                )
                // Show the full date picker if the draft date is not today or yesterday
                let calendar = Calendar.current
                let today = calendar.startOfDay(for: .now)
                let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
                let draftDay = calendar.startOfDay(for: model.editorDraft.date)
                showCustomDatePicker = draftDay != today && draftDay != yesterday
            }
        }
    }

    // MARK: - Date quick-pick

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
                DatePicker(
                    "Date",
                    selection: dateBinding,
                    displayedComponents: .date
                )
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

    private var title: String {
        switch model.editorMode {
        case .create:
            "Add Transaction"
        case .edit:
            "Edit Transaction"
        }
    }

    private var saveButtonTitle: String {
        switch model.editorMode {
        case .create:
            "Create"
        case .edit:
            "Save"
        }
    }

    private var categoryBinding: Binding<UUID?> {
        Binding(
            get: { model.editorDraft.categoryId },
            set: { model.editorDraft.categoryId = $0 }
        )
    }

    private var currencyBinding: Binding<String> {
        Binding(
            get: { model.editorDraft.currency },
            set: { model.editorDraft.currency = String($0.prefix(3)).uppercased() }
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

#Preview {
    TransactionEditorView(model: TransactionsFeatureModel(
        transactionsRepository: MockTransactionsRepository(),
        categoriesRepository: MockCategoriesRepository()
    ))
}
