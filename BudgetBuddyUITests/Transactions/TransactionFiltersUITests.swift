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

    /// Enables the End Date filter and applies it. End Date = .now (rather than Start Date)
    /// keeps ALL past mock transactions, so the list stays populated and the chip row renders.
    private func applyDateRangeFilter() {
        let endDateSwitch = app.switches["transactions.filtersSheet.endDate.toggle"].switches["0"]
        if endDateSwitch.waitForExistence(timeout: 3) {
            endDateSwitch.tap()
        }

        let applyButton = app.buttons["Apply"].firstMatch
        XCTAssertTrue(waitFor(applyButton))
        applyButton.tap()
    }

    func test_activeFilter_showsRemovableChip() {
        navigateToTransactions()
        openFilters()
        applyDateRangeFilter()

        // The active filter now renders as a removable chip showing "Date range".
        let chip = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS[c] 'date range'")
        ).firstMatch
        XCTAssertTrue(waitFor(chip), "Active date filter should appear as a 'Date range' chip")
    }

    func test_clearAll_removesActiveFilters() {
        navigateToTransactions()
        openFilters()
        applyDateRangeFilter()

        let clearAll = app.buttons["transactions.clearFiltersButton"].firstMatch
        XCTAssertTrue(waitFor(clearAll), "Clear All should be available while a filter is active")
        clearAll.tap()

        // After clearing, the chip row disappears.
        let chip = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS[c] 'date range'")
        ).firstMatch
        XCTAssertFalse(chip.waitForExistence(timeout: 2), "Clearing all filters should remove the chips")
    }
}
