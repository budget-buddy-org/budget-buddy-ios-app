import XCTest

final class TransactionFiltersUITests: UITestCase {

    private func navigateToTransactions() {
        tapTab("Transactions")
        XCTAssertTrue(waitFor(app.navigationBars["Transactions"]))
    }

    private func openFilters() {
        let filtersButton = app.buttons.matching(identifier: "transactions.filtersButton").firstMatch
        XCTAssertTrue(waitFor(filtersButton))
        filtersButton.tap()
        XCTAssertTrue(waitFor(app.navigationBars["Filters"]), "Filters sheet should open")
    }

    func test_filterButton_opensFiltersSheet() {
        navigateToTransactions()
        openFilters()
    }

    func test_activeFilter_showsSummaryLabel() {
        navigateToTransactions()
        openFilters()

        // Toggle the End Date switch (boundBy: 1). Using End Date instead of Start Date is key:
        // • Start Date = .now filters OUT all past mock transactions → empty list → headerSection
        //   (which contains the filter summary Label) is only rendered in the non-empty List
        //   branch of transactionsContent, so the label never appears.
        // • End Date = .now keeps ALL past mock transactions (they all satisfy date ≤ now) →
        //   list stays populated → headerSection renders with the "Date range" summary.
        // Using element(boundBy:) avoids relying on the cell label text, which some iOS versions
        // suffix with the switch state ("…, off").
        let endDateSwitch = app.switches["transactions.filtersSheet.endDate.toggle"].switches["0"]
        if endDateSwitch.waitForExistence(timeout: 3) {
            endDateSwitch.tap()
        }

        let applyButton = app.buttons["Apply"].firstMatch
        XCTAssertTrue(waitFor(applyButton))
        applyButton.tap()

        // The active-filter summary label shows text like "Date range" when a date filter is set.
        // Match against the displayed text content rather than the accessibility identifier,
        // since the Label element type can vary depending on SwiftUI's accessibility layout.
        let summaryText = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS[c] 'date range'")
        ).firstMatch
        XCTAssertTrue(waitFor(summaryText), "Active date filter should show 'Date range' in the filter summary")
    }
}
