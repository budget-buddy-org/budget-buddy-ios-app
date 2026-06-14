import BudgetBuddySharedUI
import SwiftUI
import Charts
import BudgetBuddyContracts

struct ChartsRootView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var model = ChartsFeatureModel()
    @State private var layoutStore: ChartLayoutStore?
    @State private var showEditDashboard = false
    @AppStorage("charts.selectedRange") private var savedRangeRaw: String = TimeRange.thisMonth.rawValue

#if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
#endif

    var body: some View {
        @Bindable var model = model
        content
            .navigationTitle("Charts")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    TimeRangeMenu(selection: $model.selectedRange)
                        .accessibilityIdentifier(AID.Charts.rangeMenuButton)
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { showEditDashboard = true } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Edit Dashboard")
                }
            }
            .task {
                if layoutStore == nil {
                    layoutStore = ChartLayoutStore(modelContext: modelContext)
                }
                if let range = TimeRange(rawValue: savedRangeRaw), range != model.selectedRange {
                    model.selectedRange = range
                } else {
                    await model.loadIfNeeded()
                }
            }
            .onChange(of: model.selectedRange) { _, newValue in
                savedRangeRaw = newValue.rawValue
            }
            .sheet(isPresented: $showEditDashboard) {
                if let store = layoutStore {
                    ChartsDashboardEditView(store: store, model: model)
                }
            }
#if os(macOS)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
#endif
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .idle, .loading:
            ChartsSkeletonView()
        case .empty:
            ContentUnavailableView(
                "No Data",
                systemImage: "chart.pie",
                description: Text("Add transactions to see your charts.")
            )
        case .error(let error):
            FeatureErrorView(title: "Couldn't Load Charts", appError: error) {
                Task { await model.load() }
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

                if let store = layoutStore {
                    if store.visibleCards.isEmpty {
                        ContentUnavailableView(
                            "No Charts",
                            systemImage: "chart.bar.xaxis",
                            description: Text("Tap ⚙ to add charts to your dashboard.")
                        )
                    } else {
                        chartGrid(store: store)
                    }
                }
            }
            .padding()
        }
    }

    @ViewBuilder
    private func chartGrid(store: ChartLayoutStore) -> some View {
#if os(iOS)
        if horizontalSizeClass == .compact {
            VStack(spacing: 24) {
                ForEach(store.visibleCards, id: \.typeRaw) { config in
                    chartSection(config: config, store: store)
                }
            }
            .animation(.snappy, value: store.visibleCards.map(\.typeRaw))
        } else {
            twoColumnGrid(store: store)
        }
#else
        twoColumnGrid(store: store)
#endif
    }

    private func twoColumnGrid(store: ChartLayoutStore) -> some View {
        Grid(horizontalSpacing: 16, verticalSpacing: 20) {
            ForEach(computeGridRows(from: store.visibleCards)) { row in
                GridRow {
                    chartSection(config: row.primary, store: store)
                        .gridCellColumns(row.spansFullWidth ? 2 : 1)
                    if let secondary = row.secondary {
                        chartSection(config: secondary, store: store)
                    } else if !row.spansFullWidth {
                        Color.clear
                    }
                }
            }
        }
        .animation(.snappy, value: store.visibleCards.map(\.typeRaw))
    }

    private func chartSection(config: ChartCardConfig, store: ChartLayoutStore) -> some View {
        let chart = chartContent(for: config.type, model: model)
        return ChartSection(title: config.type.title) {
            if config.type.usesDynamicHeight {
                chart
            } else {
                chart.frame(height: config.size.height)
            }
        }
        .transition(.asymmetric(
            insertion: .scale(scale: 0.95).combined(with: .opacity),
            removal: .scale(scale: 0.95).combined(with: .opacity)
        ))
    }

    // MARK: - Grid row helpers

    private struct ChartRowLayout: Identifiable {
        let id: String
        let primary: ChartCardConfig
        let secondary: ChartCardConfig?
        let spansFullWidth: Bool
    }

    private func computeGridRows(from cards: [ChartCardConfig]) -> [ChartRowLayout] {
        var rows: [ChartRowLayout] = []
        var smallBuffer: [ChartCardConfig] = []
        for config in cards {
            if config.size == .small {
                smallBuffer.append(config)
                if smallBuffer.count == 2 {
                    rows.append(ChartRowLayout(
                        id: "\(smallBuffer[0].typeRaw)|\(smallBuffer[1].typeRaw)",
                        primary: smallBuffer[0], secondary: smallBuffer[1], spansFullWidth: false
                    ))
                    smallBuffer = []
                }
            } else {
                if let orphan = smallBuffer.first {
                    rows.append(ChartRowLayout(
                        id: orphan.typeRaw, primary: orphan, secondary: nil, spansFullWidth: false
                    ))
                    smallBuffer = []
                }
                rows.append(ChartRowLayout(
                    id: config.typeRaw, primary: config, secondary: nil, spansFullWidth: true
                ))
            }
        }
        if let last = smallBuffer.first {
            rows.append(ChartRowLayout(
                id: last.typeRaw, primary: last, secondary: nil, spansFullWidth: false
            ))
        }
        return rows
    }

    // MARK: - Helpers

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
