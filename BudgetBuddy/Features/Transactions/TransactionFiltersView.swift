import BudgetBuddyContracts
import SwiftUI

struct TransactionFiltersView: View {
    let model: TransactionsFeatureModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var model = model
        return NavigationStack {
            Form {
                Section("Category") {
                    Picker("Category", selection: $model.draftFilters.categoryId) {
                        Text("All Categories").tag(UUID?.none)
                        ForEach(model.categories) { category in
                            Text(category.name).tag(UUID?.some(category.id))
                        }
                    }
                }

                Section("Date Range") {
                    Toggle("Start Date", isOn: startEnabledBinding.animation())
                    if model.draftFilters.start != nil {
                        DatePicker("Start", selection: startDateBinding, displayedComponents: .date)
                    }

                    Toggle("End Date", isOn: endEnabledBinding.animation())
                        .accessibilityIdentifier(AID.Transactions.filtersSheetEndDateToggle)

                    if model.draftFilters.end != nil {
                        DatePicker("End", selection: endDateBinding, displayedComponents: .date)
                    }
                }

                Section("Type") {
                    Picker("Type", selection: $model.draftFilters.type) {
                        Text("All Types").tag(TransactionType?.none)
                        ForEach(TransactionType.allCases, id: \.self) { type in
                            Text(type.rawValue.capitalized).tag(TransactionType?.some(type))
                        }
                    }
                }

                Section("Sort") {
                    Picker("Sort", selection: $model.draftFilters.sort) {
                        Text("Newest First").tag(TransactionsAPI.Sort_listTransactions.desc)
                        Text("Oldest First").tag(TransactionsAPI.Sort_listTransactions.asc)
                    }
                }
            }
            .navigationTitle("Filters")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        model.dismissSheet()
                        dismiss()
                    }
                }

                ToolbarItem(placement: .destructiveAction) {
                    Button("Reset") {
                        model.resetDraftFilters()
                    }
                    // Only actionable when there's something to clear, so it no longer
                    // reads as an always-available destructive action.
                    .disabled(model.draftFilters.isEmpty)
                    .accessibilityIdentifier(AID.Transactions.filtersResetButton)
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        Task {
                            await model.applyFilters()
                            dismiss()
                        }
                    }
                }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    private var startEnabledBinding: Binding<Bool> {
        Binding(
            get: { model.draftFilters.start != nil },
            set: { model.draftFilters.start = $0 ? (model.draftFilters.start ?? .now) : nil }
        )
    }

    private var endEnabledBinding: Binding<Bool> {
        Binding(
            get: { model.draftFilters.end != nil },
            set: { model.draftFilters.end = $0 ? (model.draftFilters.end ?? .now) : nil }
        )
    }

    private var startDateBinding: Binding<Date> {
        Binding(
            get: { model.draftFilters.start ?? .now },
            set: { model.draftFilters.start = $0 }
        )
    }

    private var endDateBinding: Binding<Date> {
        Binding(
            get: { model.draftFilters.end ?? .now },
            set: { model.draftFilters.end = $0 }
        )
    }
}

#Preview {
    TransactionFiltersView(model: TransactionsFeatureModel(
        transactionsRepository: MockTransactionsRepository(),
        categoriesRepository: MockCategoriesRepository()
    ))
}
