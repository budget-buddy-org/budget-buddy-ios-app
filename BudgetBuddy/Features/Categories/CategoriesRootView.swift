import BudgetBuddyContracts
import SwiftUI
import FactoryKit
import BudgetBuddyShared
import BudgetBuddySharedUI

struct CategoriesRootView: View {
    @State private var model = CategoriesFeatureModel()

    var body: some View {
        categoriesContent
            .navigationTitle("Categories")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        model.presentCreate()
                    } label: {
                        Label("Add Category", systemImage: "plus")
                    }
                    .buttonStyle(.glassProminent)
                    .accessibilityIdentifier(AID.Categories.addButton)
                }
            }
            .task {
                await model.loadIfNeeded()
            }
            .sheet(item: sheetBinding) { _ in
                CategoryEditorView(model: model)
            }
            .refreshable {
                await model.refresh()
            }
            .confirmationDialog(
                "Delete this category?",
                isPresented: deleteDialogBinding,
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    Task {
                        await model.confirmDelete()
                    }
                }
                Button("Cancel", role: .cancel) {
                    model.cancelDelete()
                }
            } message: {
                Text("This action cannot be undone.")
            }
#if os(macOS)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
#endif
    }

    @ViewBuilder
    private var categoriesContent: some View {
        switch model.viewState {
        case .idle:
            ContentUnavailableView {
                ProgressView("Loading Categories")
            }
        case .loading where model.categories.isEmpty:
            ContentUnavailableView {
                ProgressView("Loading Categories")
            }
        case .empty:
            ContentUnavailableView(
                "No Categories",
                systemImage: "tray",
                description: Text("Add a category to get started.")
            )
        case .error(let appError) where model.categories.isEmpty:
            ContentUnavailableView {
                Label(
                    appError.isTransport ? "Service Unavailable" : "Couldn’t Load Categories",
                    systemImage: appError.isTransport ? "exclamationmark.icloud" : "exclamationmark.triangle"
                )
            } description: {
                Text(appError.isTransport
                    ? "The server couldn’t be reached. Check your connection and try again."
                    : appError.localizedDescription)
            } actions: {
                Button("Retry") {
                    Task {
                        await model.reload()
                    }
                }
            }
        default:
            List {
                if case .error(let appError) = model.viewState, !model.categories.isEmpty {
                    Section {
                        Label(
                            appError.isTransport ? "Service Unavailable" : appError.localizedDescription,
                            systemImage: appError.isTransport ? "exclamationmark.icloud" : "exclamationmark.triangle"
                        )
                        .foregroundStyle(.orange)
                    }
                }

                Section {
                    ForEach(model.categories) { category in
                        CategoryRow(
                            category: category,
                            currencyCode: model.displayCurrency,
                            onEdit: {
                                Task {
                                    await model.presentEdit(categoryId: category.id)
                                }
                            },
                            onDelete: {
                                model.requestDelete(categoryId: category.id)
                            }
                        )
                        .task {
                            await model.loadMoreIfNeeded(currentItem: category)
                        }
                    }

                    if model.isLoadingMore {
                        HStack {
                            Spacer()
                            ProgressView()
                            Spacer()
                        }
                    }
                }
            }
            .appListStyle()
        }
    }

    private var sheetBinding: Binding<CategoriesFeatureModel.Sheet?> {
        Binding(
            get: { model.presentedSheet },
            set: { _ in model.dismissSheet() }
        )
    }

    private var deleteDialogBinding: Binding<Bool> {
        Binding(
            get: { model.deleteConfirmationID != nil },
            set: { isPresented in
                if !isPresented {
                    model.cancelDelete()
                }
            }
        )
    }
}

private struct CategoryRow: View {
    let category: BudgetBuddyContracts.Category
    let currencyCode: String
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        // A plain-styled Button makes the whole row tappable to edit while keeping the
        // static row appearance; swipe actions and the context menu stay available.
        Button(action: onEdit) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(category.name)
                        .font(.rowTitle)
                }
                Spacer()
                if let budget = category.monthlyBudget {
                    Text(formattedBudget(budget))
                        .font(.rowAmount)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Monthly budget \(formattedBudget(budget))")
                } else {
                    Text("No limit")
                        .font(.rowAmount)
                        .foregroundStyle(.tertiary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("\(AID.Categories.categoryRow).\(category.name)")
        .swipeActions {
            Button("Delete", role: .destructive, action: onDelete)
            Button("Edit", action: onEdit)
                .tint(.blue)
        }
        .contextMenu {
            Button("Edit", action: onEdit)
            Button("Delete", role: .destructive, action: onDelete)
        }
    }

    private func formattedBudget(_ minorUnits: Int64) -> String {
        TransactionAmountFormatter.string(fromMinorUnits: minorUnits, currencyCode: currencyCode)
    }
}

#Preview {
    let _ = Container.registerMocks()
    NavigationStack { CategoriesRootView() }
}
