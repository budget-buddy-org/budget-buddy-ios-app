import BudgetBuddyContracts
import SwiftUI

struct TransactionFiltersView: View {
    let model: TransactionsFeatureModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Category") {
                    Picker("Category", selection: categoryBinding) {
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
                    Picker("Type", selection: typeBinding) {
                        Text("All Types").tag(TransactionType?.none)
                        ForEach(TransactionType.allCases, id: \.self) { type in
                            Text(type.rawValue.capitalized).tag(TransactionType?.some(type))
                        }
                    }
                }

                Section("Sort") {
                    Picker("Sort", selection: sortBinding) {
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
        }
    }

    private var categoryBinding: Binding<UUID?> {
        Binding(
            get: { model.draftFilters.categoryId },
            set: { model.draftFilters.categoryId = $0 }
        )
    }

    private var typeBinding: Binding<TransactionType?> {
        Binding(
            get: { model.draftFilters.type },
            set: { model.draftFilters.type = $0 }
        )
    }

    private var sortBinding: Binding<TransactionsAPI.Sort_listTransactions> {
        Binding(
            get: { model.draftFilters.sort },
            set: { model.draftFilters.sort = $0 }
        )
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
