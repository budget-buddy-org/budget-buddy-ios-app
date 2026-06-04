import XCTest

final class ChartsUITests: UITestCase {

    private func navigateToCharts() {
        // Charts is reached from a button on the Dashboard (it is no longer a tab).
        tapTab("Dashboard")
        app.buttons["Charts"].firstMatch.tap()
        XCTAssertTrue(waitFor(app.navigationBars["Charts"]))
    }

    func test_chartsTab_loads() {
        navigateToCharts()
        // Charts either shows loaded content or a loading/empty state.
        let loadedOrEmpty =
            app.staticTexts["Spending by Category"].waitForExistence(timeout: 5) ||
            app.staticTexts["No Data"].waitForExistence(timeout: 1)
        XCTAssertTrue(loadedOrEmpty, "Charts screen should show content or empty state")
    }

    func test_rangeMenuButton_isVisible() {
        navigateToCharts()
        let rangeMenu = app.buttons.matching(identifier: "charts.rangeMenuButton").firstMatch
        XCTAssertTrue(waitFor(rangeMenu), "Range menu button should be visible in Charts toolbar")
    }

    func test_rangeSelector_changesRange() {
        navigateToCharts()

        let rangeMenu = app.buttons.matching(identifier: "charts.rangeMenuButton").firstMatch
        guard waitFor(rangeMenu) else { return }
        rangeMenu.tap()

        let yearOption = app.buttons["Year"].firstMatch
        XCTAssertTrue(waitFor(yearOption))
        yearOption.tap()

        // After selection, menu label should reflect the new range.
        XCTAssertTrue(waitFor(app.buttons["Year"], timeout: 3), "Range menu label should update to 'Year'")
    }
}
