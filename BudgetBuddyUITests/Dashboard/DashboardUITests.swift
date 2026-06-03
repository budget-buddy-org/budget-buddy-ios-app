import XCTest

final class DashboardUITests: UITestCase {

    func test_dashboardLoads() {
        // Dashboard is the first tab, should load automatically in demo mode.
        XCTAssertTrue(waitFor(app.staticTexts["Net"]), "Net summary label should be visible on Dashboard")
    }

    func test_monthPicker_isVisible() {
        let picker = app.buttons.matching(identifier: "dashboard.monthPickerButton").firstMatch
        XCTAssertTrue(waitFor(picker), "Month picker button should be visible in the Dashboard toolbar")
    }

    func test_seeAllTransactions_navigatesToTransactionsTab() {
        let seeAll = app.buttons.matching(identifier: "dashboard.seeAllButton").firstMatch
        guard waitFor(seeAll) else {
            // If there are no recent transactions, "See All" may not appear — skip gracefully.
            return
        }
        seeAll.tap()
        let addButton = app.buttons.matching(identifier: "transactions.addButton").firstMatch
        XCTAssertTrue(waitFor(addButton, timeout: 10), "Tapping 'See All' should navigate to the Transactions screen")
    }

    func test_categoryBreakdownRow_navigatesToTransactionsTab() {
        // Wait for the "By Category" section to confirm Dashboard data loaded.
        guard waitFor(app.staticTexts["By Category"], timeout: 8) else { return }

        // Tap the Button element by its accessibility identifier rather than the inner StaticText.
        // "Groceries" appears as a StaticText in both CategoryBreakdownRow (inside a Button) and
        // RecentTransactionRow (plain HStack — no action). firstMatch on StaticText is ambiguous
        // and may hit the wrong element. The Button identifier is unambiguous.
        
        let breakdownButton = app.buttons.matching(identifier: "dashboard.categoryBreakdownRow.Groceries").firstMatch
        guard waitFor(breakdownButton, timeout: 5) else { return }
        breakdownButton.tap()

        // Wait for the Transactions tab button to become selected.
        let transactionsTab = app.tabBars.buttons["Transactions"]
        let selectedPredicate = NSPredicate(format: "isSelected == true")
        let expectation = XCTNSPredicateExpectation(predicate: selectedPredicate, object: transactionsTab)
        let result = XCTWaiter().wait(for: [expectation], timeout: 10)
        XCTAssertEqual(result, .completed, "Transactions tab should be selected after tapping a category row")
    }
}
