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
            .destructiveConfirmation(
                "Delete this category?",
                isPresented: deleteDialogBinding,
                message: "This action cannot be undone."
            ) {
                // Capture the ID synchronously here — the binding setter fires
                // after this action, so cancelDelete() can't race us.
                if let id = model.deleteConfirmationID {
                    Task { await model.confirmDelete(categoryId: id) }
                }
            }
            // Discrete action failures (a failed delete, or failing to open the editor) → alert.
            .errorAlert(message: actionErrorBinding)
            // Background refresh/pagination failures with data still on screen → transient toast.
            .errorToast(message: transientErrorBinding) {
                Task { await model.reload() }
            }
#if os(macOS)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
#endif
    }

    private var actionErrorBinding: Binding<String?> {
        Binding(
            get: { model.actionErrorMessage },
            set: { if $0 == nil { model.dismissActionError() } }
        )
    }

    private var transientErrorBinding: Binding<String?> {
        Binding(
            get: { model.transientErrorMessage },
            set: { if $0 == nil { model.dismissTransientError() } }
        )
    }

    @ViewBuilder
    private var categoriesContent: some View {
        switch model.viewState {
        case .idle:
            CategoriesSkeletonView()
        case .loading where model.categories.isEmpty:
            CategoriesSkeletonView()
        // Gate the empty state on the *shared store* being empty, not just the cached viewState.
        // A category created on another screen (e.g. the transaction editor) lands in the store
        // and, via observation, re-renders this view — but a stale `.empty` snapshot would still
        // hide it. Falling through to the list whenever categories actually exist keeps the two
        // screens in sync.
        case .empty where model.categories.isEmpty:
            ContentUnavailableView(
                "No Categories",
                systemImage: "tray",
                description: Text("Add a category to get started.")
            )
        case .error(let appError) where model.categories.isEmpty:
            FeatureErrorView(title: "Couldn’t Load Categories", appError: appError) {
                Task { await model.reload() }
            }
        default:
            List {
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

/// Layout-accurate loading placeholder for the Categories list.
///
/// Reuses the real `CategoryRow` fed representative sample categories, then
/// redacts and shimmers the whole list via `.skeleton`, so the redacted shapes
/// line up with the loaded rows and the transition has no visible shift.
private struct CategoriesSkeletonView: View {
    private static let samples: [BudgetBuddyContracts.Category] = (0..<6).map { index in
        BudgetBuddyContracts.Category(
            id: UUID(),
            name: "Category placeholder",
            // Alternate budgeted/unbudgeted rows so the skeleton reserves space for
            // both the amount and the "No limit" trailing label.
            monthlyBudget: index.isMultiple(of: 2) ? 50_000 : nil
        )
    }

    var body: some View {
        List {
            Section {
                ForEach(Self.samples) { category in
                    // Empty actions: the skeleton is non-interactive (`.allowsHitTesting(false)`).
                    CategoryRow(
                        category: category,
                        currencyCode: "USD",
                        onEdit: { /* non-interactive skeleton */ },
                        onDelete: { /* non-interactive skeleton */ }
                    )
                }
            }
        }
        .appListStyle()
        .skeleton(label: "Loading categories")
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
            // Intentionally NOT `role: .destructive`: a destructive swipe action makes the
            // List/UICollectionView animate the row out the moment the swipe commits, on the
            // assumption the data is being deleted. But `onDelete` only *requests* confirmation —
            // the actual removal is deferred behind the alert (and never happens on cancel). The
            // pre-removed cell then mismatches the later data change and trips a `UICollectionView`
            // "invalid number of items" batch-update assertion — a hard crash. Tinting red keeps
            // the destructive affordance without the premature removal animation.
            Button("Delete", action: onDelete)
                .tint(.red)
            Button("Edit", action: onEdit)
                .tint(.blue)
        }
        .contextMenu {
            Button("Edit", action: onEdit)
            // Context menus don't drive collection-view row animations, so the destructive role
            // is safe here and keeps the standard styling/semantics.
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
