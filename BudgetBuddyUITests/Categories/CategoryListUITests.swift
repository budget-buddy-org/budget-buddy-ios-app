import XCTest

final class CategoryListUITests: UITestCase {

    private func navigateToCategories() {
        tapTab("Categories")
        XCTAssertTrue(waitFor(app.navigationBars["Categories"]))
    }

    func test_categoriesList_visible() {
        navigateToCategories()
        // Use known mock-data text — identifier-based cell queries don't reach the cell wrapper in XCTest.
        XCTAssertTrue(
            waitFor(app.staticTexts["Groceries"], timeout: 10),
            "Categories list should show mock data"
        )
    }

    func test_tapCategoryRow_opensEditor() {
        navigateToCategories()

        // Tapping anywhere on the row (not just the swipe action) should open the editor.
        let groceriesText = app.staticTexts["Groceries"].firstMatch
        XCTAssertTrue(waitFor(groceriesText, timeout: 10), "Categories list should show mock data")
        groceriesText.tap()

        XCTAssertTrue(
            waitFor(app.navigationBars["Edit Category"]),
            "Tapping a category row should open its editor"
        )
    }

    func test_deleteCategory() {
        navigateToCategories()

        // Swipe directly on the category name text; the swipe propagates to the cell's swipe actions.
        let groceriesText = app.staticTexts["Groceries"].firstMatch
        guard waitFor(groceriesText, timeout: 10) else { return }
        groceriesText.swipeLeft()

        let deleteButton = app.buttons["Delete"].firstMatch
        XCTAssertTrue(waitFor(deleteButton))
        deleteButton.tap()

        // Confirm in the deletion alert.
        let confirmDelete = app.buttons["Delete"].firstMatch
        XCTAssertTrue(waitFor(confirmDelete))
        confirmDelete.tap()
    }
}
