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

    func test_tapTransactionRow_opensEditor() {
        navigateToTransactions()

        // Tapping anywhere on the row (not just the swipe action) should open the editor.
        let transactionText = app.staticTexts["Weekly groceries"].firstMatch
        XCTAssertTrue(waitFor(transactionText, timeout: 10), "Transactions list should show mock data")
        transactionText.tap()

        XCTAssertTrue(
            waitFor(app.navigationBars["Edit Transaction"]),
            "Tapping a transaction row should open its editor"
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

    /// Regression test for the swipe-to-delete crash: deleting one of several transactions
    /// on the *same day* removes a row from a day section that survives. A `role: .destructive`
    /// swipe action made UIKit pre-commit its own row-removal animation, which mismatched the
    /// deferred (alert-confirmed) data change and tripped a `UICollectionView` "invalid number
    /// of items" batch-update assertion — a hard crash. "Morning coffee" shares today's section
    /// with "Weekly groceries", so deleting it exercises exactly that surviving-section path.
    func test_deleteSameDayTransaction_doesNotCrash() {
        navigateToTransactions()

        let coffee = app.staticTexts["Morning coffee"].firstMatch
        guard waitFor(coffee, timeout: 10) else { return }
        coffee.swipeLeft()

        let deleteButton = app.buttons["Delete"].firstMatch
        XCTAssertTrue(waitFor(deleteButton))
        deleteButton.tap()

        let confirmDelete = app.buttons["Delete"].firstMatch
        XCTAssertTrue(waitFor(confirmDelete))
        confirmDelete.tap()

        // The other same-day row stays; the app must remain alive (no batch-update crash).
        XCTAssertTrue(app.staticTexts["Weekly groceries"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.state, .runningForeground, "App crashed deleting a same-day transaction")
    }

}
