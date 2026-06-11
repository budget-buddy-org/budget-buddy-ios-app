import BudgetBuddyContracts
import BudgetBuddyShared
import BudgetBuddySharedUI
import SwiftUI

/// The date-grouped transaction list shared by the Transactions screen and the search
/// surface. Renders an optional `header` (the Transactions screen injects the filter-chip
/// row; search injects nothing), the inline-error banner, per-day sections with a running
/// net total, and a "load more" footer driven by scroll position.
struct TransactionDayList<Header: View>: View {
    let model: TransactionsFeatureModel
    @ViewBuilder var header: Header

    /// Gap between the clock glyph and "Tomorrow" in the section header. The default `Label`
    /// spacing reads too wide against a section title, so we tighten it via the iOS 26
    /// `labelIconToTitleSpacing` API; `@ScaledMetric` keeps the gap proportional as Dynamic
    /// Type grows.
    @ScaledMetric(relativeTo: .subheadline) private var headerIconSpacing: CGFloat = 6

    init(model: TransactionsFeatureModel, @ViewBuilder header: () -> Header) {
        self.model = model
        self.header = header()
    }

    var body: some View {
        List {
            header

            ForEach(model.groupedTransactions) { day in
                Section {
                    ForEach(day.transactions) { transaction in
                        transactionRow(transaction)
                    }
                } header: {
                    dayHeader(day)
                }
                // Pin an explicit identity to each section. Without it, `List` diffs these
                // `ForEach`-generated sections positionally and can leave a stale (ghost)
                // header — the old date + net total — behind after a delete removes a day or
                // changes a day's running total. See issue #73.
                .id(day.id)
            }

            if model.isLoadingMore {
                Section {
                    ListLoadingFooter()
                }
            }
        }
        .appListStyle()
        .onScrollGeometryChange(for: Bool.self) { geo in
            geo.contentOffset.y + geo.containerSize.height >= geo.contentSize.height - 300
        } action: { _, isNearBottom in
            if isNearBottom {
                Task { await model.loadMore() }
            }
        }
    }

    private func transactionRow(_ transaction: BudgetBuddyContracts.Transaction) -> some View {
        TransactionRow(
            transaction: transaction,
            categoryName: model.categoryName(for: transaction),
            onEdit: {
                Task { await model.presentEdit(transactionID: transaction.id) }
            },
            onDelete: {
                model.requestDelete(transactionID: transaction.id)
            }
        )
    }

    private func dayHeader(_ day: TransactionsFeatureModel.TransactionDay) -> some View {
        HStack {
            dayLabelView(day.id)
            Spacer()
            if let currency = day.currency {
                Text(dayNetLabel(net: day.net, currencyCode: currency))
                    .fontWeight(.regular)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .textCase(nil)
        .accessibilityElement(children: .combine)
    }

    /// The leading label for a day section. Tomorrow's group (the newest the capped request
    /// can return) gets a clock glyph + "Tomorrow" to flag that it hasn't happened yet; all
    /// other days render a plain relative/absolute date. `Label` exposes only its title to
    /// VoiceOver, so the decorative clock isn't announced when the header is combined.
    @ViewBuilder
    private func dayLabelView(_ date: Date) -> some View {
        if Calendar.current.isDateInTomorrow(date) {
            Label("Tomorrow", systemImage: "clock")
                .labelIconToTitleSpacing(headerIconSpacing)
        } else {
            dayLabel(date)
        }
    }

    /// Day net total. Positive nets get an explicit `+`; the currency formatter already
    /// renders `-` for negatives and no sign for zero.
    private func dayNetLabel(net: Int64, currencyCode: String) -> String {
        let formatted = TransactionAmountFormatter.string(fromMinorUnits: net, currencyCode: currencyCode)
        return net > 0 ? "+" + formatted : formatted
    }

    /// Returns a localizable `Text` so the relative-day labels participate in
    /// `Localizable.strings` lookup; the formatted absolute date is a `String`
    /// value and bypasses localization automatically.
    private func dayLabel(_ date: Date) -> Text {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return Text("Today") }
        if calendar.isDateInYesterday(date) { return Text("Yesterday") }
        // No future-day cases here: `dayLabelView` intercepts tomorrow (the newest the capped
        // request returns), so this only ever formats today-or-earlier dates.
        // Omit the year for dates in the current year; show it otherwise.
        let isCurrentYear = calendar.isDate(date, equalTo: .now, toGranularity: .year)
        let format = isCurrentYear
            ? Date.FormatStyle.dateTime.day().month(.abbreviated)
            : Date.FormatStyle.dateTime.day().month(.abbreviated).year()
        return Text(date.formatted(format))
    }
}

/// Convenience for the common headerless case (e.g. the search results list).
extension TransactionDayList where Header == EmptyView {
    init(model: TransactionsFeatureModel) {
        self.init(model: model) { EmptyView() }
    }
}

/// Layout-accurate loading placeholder for the date-grouped transaction list.
///
/// Reuses the real `TransactionRow` and the day-header layout fed representative
/// sample values, then redacts and shimmers the whole list via `.skeleton`, so
/// the redacted shapes match the loaded rows and the transition has no shift.
struct TransactionsSkeletonView: View {
    private static let dayCount = 2
    private static let rowsPerDay = 4

    private static let sampleTransaction = BudgetBuddyContracts.Transaction(
        id: UUID(),
        categoryId: UUID(),
        amount: 12_000,
        type: .expense,
        currency: "USD",
        date: Date(timeIntervalSinceNow: -86_400),
        description: "Transaction placeholder"
    )

    var body: some View {
        List {
            ForEach(0..<Self.dayCount, id: \.self) { _ in
                Section {
                    ForEach(0..<Self.rowsPerDay, id: \.self) { _ in
                        // Empty actions: the skeleton is non-interactive (`.allowsHitTesting(false)`).
                        TransactionRow(
                            transaction: Self.sampleTransaction,
                            categoryName: "Category placeholder",
                            onEdit: { /* non-interactive skeleton */ },
                            onDelete: { /* non-interactive skeleton */ }
                        )
                    }
                } header: {
                    HStack {
                        Text("Yesterday")
                        Spacer()
                        Text("+$000.00")
                            .monospacedDigit()
                    }
                    .textCase(nil)
                }
            }
        }
        .appListStyle()
        .skeleton(label: "Loading transactions")
    }
}

struct TransactionRow: View {
    let transaction: BudgetBuddyContracts.Transaction
    let categoryName: String?
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        // A plain-styled Button makes the whole row (including padding) tappable to edit
        // while keeping the static row appearance; swipe actions and the context menu
        // remain available for Edit/Delete.
        Button(action: onEdit) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.rowTitle)
                    if let categoryName {
                        Text(categoryName)
                            .font(.rowSubtitle)
                            .foregroundStyle(.secondary)
                    }
                    if transaction.date > .now, Calendar.current.isDateInToday(transaction.date) {
                        // Scheduled later *today*: the Today header doesn't convey that, so flag
                        // it inline. Tomorrow's rows skip this — their "Tomorrow" header already
                        // names the day, and nothing dated further out reaches the list.
                        Label("Scheduled", systemImage: "clock")
                            .font(.rowSubtitle)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel(Text("Scheduled"))
                    }
                }

                Spacer()

                Text(signedAmount)
                    .font(.rowAmount)
                    .foregroundStyle(AmountStyle.color(for: transaction.type))
                    .accessibilityLabel("\(transaction.type.rawValue.capitalized), \(amountText)")
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(AID.Transactions.transactionRow)
        .swipeActions {
            // Intentionally NOT `role: .destructive`: a destructive swipe action makes UIKit
            // pre-commit its own row-removal animation on tap, but deletion is deferred behind
            // a confirmation alert. When the row's day section survives the delete (a day with
            // other transactions), UIKit's pre-animated removal mismatches the later data change
            // and trips a `UICollectionView` "invalid number of items" batch-update assertion —
            // a hard crash. Tinting red keeps the destructive affordance without the pre-animation.
            Button("Delete", action: onDelete)
                .tint(.red)
            Button("Edit", action: onEdit)
                .tint(.blue)
        }
        .contextMenu {
            Button("Edit", action: onEdit)
            Button("Delete", role: .destructive, action: onDelete)
        }
    }

    private var title: String {
        let trimmed = transaction.description?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmed, !trimmed.isEmpty {
            return trimmed
        }
        return transaction.type == .expense ? "Expense" : "Income"
    }

    /// Amount prefixed with a sign that conveys direction now that the explicit
    /// income/expense label is gone: `+` for income, `-` for expense.
    private var signedAmount: String {
        let sign = transaction.type == .expense ? "-" : "+"
        return sign + amountText
    }

    private var amountText: String {
        TransactionAmountFormatter.string(
            fromMinorUnits: transaction.amount,
            currencyCode: transaction.currency
        )
    }
}
