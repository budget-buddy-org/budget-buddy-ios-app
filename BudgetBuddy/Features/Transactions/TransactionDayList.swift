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

    init(model: TransactionsFeatureModel, @ViewBuilder header: () -> Header) {
        self.model = model
        self.header = header()
    }

    var body: some View {
        List {
            header

            if case .error(let appError) = model.viewState, !model.transactions.isEmpty {
                Section {
                    Label(
                        appError.isTransport ? "Service Unavailable" : appError.localizedDescription,
                        systemImage: appError.isTransport ? "exclamationmark.icloud" : "exclamationmark.triangle"
                    )
                    .foregroundStyle(.orange)
                }
            }

            if !model.upcomingTransactions.isEmpty {
                Section {
                    ForEach(model.upcomingTransactions) { transaction in
                        transactionRow(transaction, scheduledDate: transaction.date)
                    }
                } header: {
                    upcomingHeader
                }
                // Stable identity for the pinned scheduled group so `List` doesn't diff it
                // positionally against the history sections below (see issue #73).
                .id("upcoming")
            }

            ForEach(model.pastDays) { day in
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
                    HStack {
                        Spacer()
                        ProgressView()
                        Spacer()
                    }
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

    /// Builds a row, optionally tagged with its scheduled date when it lives in the
    /// "Upcoming" section (where there are no per-day headers to convey the date).
    private func transactionRow(
        _ transaction: BudgetBuddyContracts.Transaction,
        scheduledDate: Date? = nil
    ) -> some View {
        TransactionRow(
            transaction: transaction,
            categoryName: model.categoryName(for: transaction),
            scheduledDate: scheduledDate,
            onEdit: {
                Task { await model.presentEdit(transactionID: transaction.id) }
            },
            onDelete: {
                model.requestDelete(transactionID: transaction.id)
            }
        )
    }

    /// Header for the pinned scheduled group. A calm clock glyph stands in for the old
    /// per-row orange "Scheduled" badge; the grouping itself now carries the meaning.
    private var upcomingHeader: some View {
        Label("Upcoming", systemImage: "clock")
            .textCase(nil)
            // Collapse to the title so VoiceOver doesn't also announce the decorative clock.
            .accessibilityLabel(Text("Upcoming"))
    }

    private func dayHeader(_ day: TransactionsFeatureModel.TransactionDay) -> some View {
        HStack {
            dayLabel(day.id)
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
        // No future-day cases here: future days are split out into the "Upcoming" section,
        // so `dayHeader` only ever renders today-or-earlier groups.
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

struct TransactionRow: View {
    let transaction: BudgetBuddyContracts.Transaction
    let categoryName: String?
    /// When set, the row sits in the "Upcoming" section: show its date inline (the
    /// section has no per-day header) with a subtle clock glyph instead of the old
    /// orange "Scheduled" badge.
    var scheduledDate: Date?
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
                    if let scheduledDate {
                        // Upcoming section: no per-day header, so the marker carries the date.
                        Label(scheduledDateText(scheduledDate), systemImage: "clock")
                            .font(.rowSubtitle)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel(Text("Scheduled, \(scheduledDateText(scheduledDate))"))
                    } else if transaction.date > .now {
                        // Scheduled later *today*: day-level grouping keeps it in the Today
                        // section, so flag it inline (the header already conveys the day).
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
            Button("Delete", role: .destructive, action: onDelete)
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

    /// Relative-where-possible date for a scheduled row: "Tomorrow", else an abbreviated
    /// date that includes the year only when it differs from the current one.
    private func scheduledDateText(_ date: Date) -> String {
        let calendar = Calendar.current
        // `upcomingTransactions` only holds days strictly after today, so "Today" can't
        // currently reach here — guarded anyway for symmetry with `dayLabel` and to stay
        // correct if the split logic ever changes.
        if calendar.isDateInToday(date) { return String(localized: "Today") }
        if calendar.isDateInTomorrow(date) { return String(localized: "Tomorrow") }
        let isCurrentYear = calendar.isDate(date, equalTo: .now, toGranularity: .year)
        let format = isCurrentYear
            ? Date.FormatStyle.dateTime.weekday(.abbreviated).day().month(.abbreviated)
            : Date.FormatStyle.dateTime.day().month(.abbreviated).year()
        return date.formatted(format)
    }
}
