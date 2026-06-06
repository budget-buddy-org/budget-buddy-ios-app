import BudgetBuddySharedUI
import SwiftUI
import Charts
import BudgetBuddyContracts

struct ChartsRootView: View {
    @State private var model = ChartsFeatureModel()
    @AppStorage("charts.selectedRange") private var savedRangeRaw: String = TimeRange.thisMonth.rawValue

    var body: some View {
        @Bindable var model = model
        content
            .navigationTitle("Charts")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    TimeRangeMenu(selection: $model.selectedRange)
                        .accessibilityIdentifier(AID.Charts.rangeMenuButton)
                }
            }
            .task {
                if let range = TimeRange(rawValue: savedRangeRaw), range != model.selectedRange {
                    model.selectedRange = range
                } else {
                    await model.loadIfNeeded()
                }
            }
            .onChange(of: model.selectedRange) { _, newValue in
                savedRangeRaw = newValue.rawValue
            }
#if os(macOS)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
#endif
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .idle, .loading:
            ContentUnavailableView {
                ProgressView("Loading Charts")
            }
        case .empty:
            ContentUnavailableView(
                "No Data",
                systemImage: "chart.pie",
                description: Text("Add transactions to see your charts.")
            )
        case .error(let error):
            ContentUnavailableView {
                Label(
                    error.isTransport ? "Service Unavailable" : "Couldn’t Load Charts",
                    systemImage: error.isTransport ? "exclamationmark.icloud" : "exclamationmark.triangle"
                )
            } description: {
                Text(error.localizedDescription)
            } actions: {
                Button("Retry") { Task { await model.load() } }
            }
        case .loaded:
            loadedContent
        }
    }

    private var loadedContent: some View {
        ScrollView {
            VStack(spacing: 24) {
                if model.availableCurrencies.count > 1 {
                    currencyPicker
                }

                SummaryCardsView(model: model)

                ChartSection(title: "Spending by Category") {
                    CategoryDonutChart(slices: model.categoryBreakdown, currency: model.displayCurrency)
                }

                ChartSection(title: "Income vs Expense") {
                    IncomeExpenseBarChart(data: model.monthlyIncomeExpense, currency: model.displayCurrency)
                }

                ChartSection(title: "Net Balance Trend") {
                    NetBalanceLineChart(points: model.netBalanceSeries, currency: model.displayCurrency)
                }

                ChartSection(title: "Top Categories") {
                    TopCategoriesBarChart(slices: model.categoryBreakdown, currency: model.displayCurrency)
                }

                ChartSection(title: "Daily Spending") {
                    DailySpendingBarChart(data: model.dailySpending, currency: model.displayCurrency)
                }
            }
            .padding()
        }
    }

    private var currencyPicker: some View {
        Picker("Currency", selection: Binding(
            get: { model.selectedCurrency ?? model.availableCurrencies.first ?? "USD" },
            set: { model.selectedCurrency = $0 }
        )) {
            ForEach(model.availableCurrencies, id: \.self) { currency in
                Text(currency).tag(currency)
            }
        }
        .pickerStyle(.segmented)
    }
}
