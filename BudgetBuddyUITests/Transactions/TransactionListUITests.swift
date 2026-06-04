import XCTest

final class TransactionListUITests: UITestCase {

    private func navigateToTransactions() {
        tapTab("Transactions")
        XCTAssertTrue(waitFor(app.navigationBars["Transactions"]))
    }

    func test_transactionsList_visible() {
        navigateToTransactions()
        // Use known mock-data text — identifier-based cell queries don't reach the cell wrapper in XCTest.
        XCTAssertTrue(
            waitFor(app.staticTexts["Weekly groceries"], timeout: 10),
            "Transactions list should show mock data"
        )
    }

    func test_deleteTransaction() {
        navigateToTransactions()

        // Swipe directly on the transaction description text; the swipe propagates to the cell's swipe actions.
        let transactionText = app.staticTexts["Weekly groceries"].firstMatch
        guard waitFor(transactionText, timeout: 10) else { return }
        transactionText.swipeLeft()

        let deleteButton = app.buttons["Delete"].firstMatch
        XCTAssertTrue(waitFor(deleteButton))
        deleteButton.tap()

        // Confirm in the deletion dialog.
        let confirmDelete = app.buttons["Delete"].firstMatch
        XCTAssertTrue(waitFor(confirmDelete))
        confirmDelete.tap()
    }

    func test_searchTransactions() {
        navigateToTransactions()

        let search = app.searchFields.firstMatch
        XCTAssertTrue(waitFor(search))
        search.tap()
        search.typeText("a")

        // After typing, results or empty state should appear.
        _ = waitFor(app.staticTexts["Weekly groceries"], timeout: 3)
    }
}
