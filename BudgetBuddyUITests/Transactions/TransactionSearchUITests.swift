import XCTest

final class TransactionSearchUITests: UITestCase {

    /// Activates the dedicated search tab (iOS 26 `Tab(role: .search)`) and returns the
    /// focused search field. The search pill is only shown in the Transactions context, so
    /// navigate there first.
    @discardableResult
    private func openSearch() -> XCUIElement {
        app.tabBars.buttons["Transactions"].tap()
        XCTAssertTrue(waitFor(app.navigationBars["Transactions"]))

        // The search-role tab presents a search field; tapping the tab (or the field) focuses it.
        let searchTab = app.tabBars.buttons["Search"].firstMatch
        XCTAssertTrue(waitFor(searchTab), "Search pill should appear while on the Transactions tab")
        searchTab.tap()

        let search = app.searchFields.firstMatch
        XCTAssertTrue(waitFor(search), "Search field should appear from the search tab")
        search.tap()
        return search
    }

    func test_searchPill_hiddenOutsideTransactions() {
        // On the Dashboard (default) the search pill is not present.
        XCTAssertTrue(waitFor(app.tabBars.buttons["Dashboard"]))
        XCTAssertFalse(
            app.tabBars.buttons["Search"].waitForExistence(timeout: 2),
            "Search pill should not be shown outside the Transactions context"
        )
    }

    func test_searchTab_focusesFieldOnOpen() {
        app.tabBars.buttons["Transactions"].tap()
        XCTAssertTrue(waitFor(app.navigationBars["Transactions"]))

        // Activate the search tab but do NOT tap the field — the field should focus itself
        // and bring up the keyboard.
        let searchTab = app.tabBars.buttons["Search"].firstMatch
        XCTAssertTrue(waitFor(searchTab))
        searchTab.tap()

        XCTAssertTrue(
            waitFor(app.keyboards.firstMatch, timeout: 5),
            "Opening search should focus the field and show the keyboard"
        )
    }

    func test_searchTab_findsMatchingTransactions() {
        let search = openSearch()
        search.typeText("groceries")

        XCTAssertTrue(
            waitFor(app.staticTexts["Weekly groceries"], timeout: 10),
            "Typing a query should surface matching mock transactions"
        )
    }

    func test_searchTab_blankQueryShowsRecentTransactions() {
        openSearch()

        // With no query typed, the search surface defaults to showing recent transactions.
        XCTAssertTrue(
            waitFor(app.staticTexts["Weekly groceries"], timeout: 10),
            "Blank search should show recent transactions rather than an empty prompt"
        )
    }

    func test_closingSearch_returnsToTransactions() {
        let search = openSearch()
        search.typeText("groceries")

        // The search-role tab exposes a "Close" control to dismiss search.
        let close = app.buttons["Close"].firstMatch
        XCTAssertTrue(waitFor(close), "Search should offer a Close control")
        close.tap()

        XCTAssertTrue(
            waitFor(app.navigationBars["Transactions"]),
            "Closing search should land on the Transactions screen"
        )
    }
}
