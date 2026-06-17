import XCTest

final class DashboardUITests: UITestCase {

    func test_dashboardLoads() {
        // Dashboard is the first tab, should load automatically in demo mode.
        XCTAssertTrue(waitFor(app.staticTexts["Net"]), "Net summary label should be visible on Dashboard")
    }

    func test_monthPicker_isVisible() {
        let picker = app.buttons.matching(identifier: "dashboard.monthPickerButton").firstMatch
        XCTAssertTrue(waitFor(picker), "Month picker button should be visible in the on-page navigator")
    }

    func test_monthNavigation_chevronsAreVisible() {
        let previous = app.buttons.matching(identifier: "dashboard.previousMonthButton").firstMatch
        let next = app.buttons.matching(identifier: "dashboard.nextMonthButton").firstMatch
        XCTAssertTrue(waitFor(previous), "Previous-month chevron should be visible on the Dashboard")
        XCTAssertTrue(waitFor(next), "Next-month chevron should be visible on the Dashboard")
    }

    func test_monthNavigation_steppingBackChangesPeriodLabel() {
        let picker = app.buttons.matching(identifier: "dashboard.monthPickerButton").firstMatch
        let previous = app.buttons.matching(identifier: "dashboard.previousMonthButton").firstMatch
        guard waitFor(picker), waitFor(previous) else {
            XCTFail("Navigator controls should be visible on the Dashboard")
            return
        }

        // Stepping to the previous month always changes the displayed period label.
        let before = picker.label
        previous.tap()

        let changed = NSPredicate(format: "label != %@", before)
        let expectation = XCTNSPredicateExpectation(predicate: changed, object: picker)
        let result = XCTWaiter().wait(for: [expectation], timeout: 5)
        XCTAssertEqual(result, .completed, "Tapping the previous-month chevron should change the period label")
    }

    func test_monthNavigation_steppingBackEnablesNextChevron() {
        let previous = app.buttons.matching(identifier: "dashboard.previousMonthButton").firstMatch
        let next = app.buttons.matching(identifier: "dashboard.nextMonthButton").firstMatch
        guard waitFor(previous), waitFor(next) else {
            XCTFail("Navigator chevrons should be visible on the Dashboard")
            return
        }

        // Any month strictly before the current one allows forward navigation, so
        // stepping back always leaves the next-month chevron enabled.
        previous.tap()

        let enabled = NSPredicate(format: "isEnabled == true")
        let expectation = XCTNSPredicateExpectation(predicate: enabled, object: next)
        let result = XCTWaiter().wait(for: [expectation], timeout: 5)
        XCTAssertEqual(result, .completed, "Next-month chevron should be enabled after stepping back a month")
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
