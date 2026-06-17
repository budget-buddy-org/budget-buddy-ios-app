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

    func test_monthStrip_isVisible() {
        let chips = app.buttons.matching(identifier: "dashboard.monthChip")
        XCTAssertTrue(waitFor(chips.firstMatch), "The month strip should show selectable month chips")
        XCTAssertGreaterThan(chips.count, 1, "The strip should offer more than one month to scrub between")
    }

    func test_monthStrip_selectingAnotherMonthUpdatesSelection() {
        let picker = app.buttons.matching(identifier: "dashboard.monthPickerButton").firstMatch
        let chips = app.buttons.matching(identifier: "dashboard.monthChip")
        guard waitFor(picker), waitFor(chips.firstMatch) else {
            XCTFail("Navigator strip should be visible on the Dashboard")
            return
        }

        // The chip just before the selected (current) month sits at the trailing end
        // of the strip; tapping it selects a different month and updates the label.
        let before = picker.label
        chips.element(boundBy: chips.count - 1).tap()

        let changed = NSPredicate(format: "label != %@", before)
        let expectation = XCTNSPredicateExpectation(predicate: changed, object: picker)
        let result = XCTWaiter().wait(for: [expectation], timeout: 5)
        XCTAssertEqual(result, .completed, "Tapping a month chip should change the selected period")
    }

    func test_thisMonthPill_appearsOffCurrentMonth_andReturns() {
        let chips = app.buttons.matching(identifier: "dashboard.monthChip")
        guard waitFor(chips.firstMatch) else {
            XCTFail("Navigator strip should be visible on the Dashboard")
            return
        }

        // Select a visible month that isn't the current one, regardless of the
        // (persisted) month the app happened to launch on.
        let currentLabel = Date.now.formatted(.dateTime.month(.wide).year())
        var selectedOther = false
        for index in 0..<chips.count {
            let chip = chips.element(boundBy: index)
            if chip.isHittable && chip.label != currentLabel {
                chip.tap()
                selectedOther = true
                break
            }
        }
        XCTAssertTrue(selectedOther, "Expected a selectable month chip other than the current month")

        // Off the current month, the "This Month" return pill should appear…
        let pill = app.buttons.matching(identifier: "dashboard.thisMonthButton").firstMatch
        XCTAssertTrue(waitFor(pill), "The 'This Month' pill should appear when off the current month")

        // …and tapping it returns to the current month, hiding the pill.
        pill.tap()
        let gone = NSPredicate(format: "exists == false")
        let expectation = XCTNSPredicateExpectation(predicate: gone, object: pill)
        let result = XCTWaiter().wait(for: [expectation], timeout: 5)
        XCTAssertEqual(result, .completed, "Tapping 'This Month' should return to the current month and hide the pill")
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
