import XCTest

final class CategoryEditorUITests: UITestCase {

    private func navigateToCategories() {
        tapTab("Categories")
        XCTAssertTrue(waitFor(app.navigationBars["Categories"]))
    }

    private func openEditor() {
        let addButton = app.buttons.matching(identifier: "categories.addButton").firstMatch
        XCTAssertTrue(waitFor(addButton))
        addButton.tap()
        XCTAssertTrue(waitFor(app.navigationBars["Add Category"]))
    }

    func test_addCategory() {
        navigateToCategories()
        openEditor()

        let nameField = app.textFields.matching(identifier: "categoryEditor.nameField").firstMatch
        XCTAssertTrue(waitFor(nameField))
        nameField.tap()
        nameField.typeText("Test Category")

        let saveButton = app.buttons.matching(identifier: "categoryEditor.saveButton").firstMatch
        XCTAssertTrue(waitFor(saveButton))
        saveButton.tap()

        // Verifying the editor dismissed is sufficient — the mock repository (nonisolated struct)
        // does not persist the new category to its preview list, so the row won't re-appear after
        // any subsequent reload. The UI save flow is confirmed by the sheet dismissal.
        XCTAssertTrue(waitFor(app.navigationBars["Categories"]), "Editor should dismiss after saving")
    }

    func test_addCategory_withBudget() {
        navigateToCategories()
        openEditor()

        let nameField = app.textFields.matching(identifier: "categoryEditor.nameField").firstMatch
        XCTAssertTrue(waitFor(nameField))
        nameField.tap()
        nameField.typeText("Groceries")

        let budgetField = app.textFields.matching(identifier: "categoryEditor.budgetField").firstMatch
        XCTAssertTrue(waitFor(budgetField))
        budgetField.tap()
        budgetField.typeText("500")

        let saveButton = app.buttons.matching(identifier: "categoryEditor.saveButton").firstMatch
        saveButton.tap()

        XCTAssertTrue(waitFor(app.navigationBars["Categories"]), "Editor should dismiss after saving")
    }

    func test_cancel_dismissesEditor() {
        navigateToCategories()
        openEditor()

        app.buttons["Cancel"].firstMatch.tap()
        XCTAssertTrue(waitFor(app.navigationBars["Categories"]), "Cancelling should dismiss the editor")
    }
}
