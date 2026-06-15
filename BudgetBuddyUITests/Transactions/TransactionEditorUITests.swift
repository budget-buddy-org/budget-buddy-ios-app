import XCTest

final class TransactionEditorUITests: UITestCase {

    private func navigateToTransactions() {
        tapTab("Transactions")
        XCTAssertTrue(waitFor(app.navigationBars["Transactions"]))
    }

    private func openEditor() {
        let addButton = app.buttons.matching(identifier: "transactions.addButton").firstMatch
        XCTAssertTrue(waitFor(addButton))
        addButton.tap()
        XCTAssertTrue(waitFor(app.navigationBars["Add Transaction"]))
    }

    /// Enters an amount via the in-app calculator keypad by tapping one digit key per character.
    private func enterAmount(_ digits: String) {
        for character in digits {
            let key = app.buttons["transactionEditor.key.\(character)"].firstMatch
            XCTAssertTrue(waitFor(key), "Keypad key \"\(character)\" should be tappable")
            key.tap()
        }
    }

    /// A category is required by the schema, so Save stays disabled until one is picked.
    private func selectCategory(_ name: String) {
        let picker = app.descendants(matching: .any)
            .matching(identifier: "transactionEditor.categoryPicker").firstMatch
        XCTAssertTrue(waitFor(picker))
        picker.tap()
        let option = app.buttons[name].firstMatch
        XCTAssertTrue(waitFor(option), "Category option \"\(name)\" should be selectable")
        option.tap()
    }

    func test_addTransaction_expense() {
        navigateToTransactions()
        openEditor()

        let typePicker = app.segmentedControls.matching(identifier: "transactionEditor.typePicker").firstMatch
        XCTAssertTrue(waitFor(typePicker))
        // Expense is the default — no need to switch.

        enterAmount("42")

        selectCategory("Groceries")

        let saveButton = app.buttons.matching(identifier: "transactionEditor.saveButton").firstMatch
        XCTAssertTrue(waitFor(saveButton))
        saveButton.tap()

        XCTAssertTrue(waitFor(app.navigationBars["Transactions"]), "Editor should dismiss after saving")
    }

    func test_addTransaction_income() {
        navigateToTransactions()
        openEditor()

        let typePicker = app.segmentedControls.matching(identifier: "transactionEditor.typePicker").firstMatch
        XCTAssertTrue(waitFor(typePicker))
        typePicker.buttons["Income"].tap()

        enterAmount("100")

        selectCategory("Groceries")

        let saveButton = app.buttons.matching(identifier: "transactionEditor.saveButton").firstMatch
        saveButton.tap()

        XCTAssertTrue(waitFor(app.navigationBars["Transactions"]), "Editor should dismiss after saving")
    }

    func test_deleteKey_longPressClearsEntireAmount() {
        navigateToTransactions()
        openEditor()

        enterAmount("42")

        let amount = app.descendants(matching: .any)
            .matching(identifier: "transactionEditor.amountField").firstMatch
        XCTAssertTrue(waitFor(amount))
        XCTAssertTrue((amount.value as? String ?? "").contains("42"),
                      "Amount should reflect the typed digits before clearing")

        // Touch and hold the delete key clears the whole amount; a quick tap removes one digit.
        let backspace = app.buttons["transactionEditor.key.backspace"].firstMatch
        XCTAssertTrue(waitFor(backspace))
        backspace.press(forDuration: 0.7)

        let cleared = NSPredicate(format: "value CONTAINS %@ AND NOT (value CONTAINS %@)", "0", "42")
        let clearedExpectation = XCTNSPredicateExpectation(predicate: cleared, object: amount)
        XCTAssertEqual(XCTWaiter().wait(for: [clearedExpectation], timeout: 3), .completed,
                       "Long-press on delete should clear the amount back to the 0 placeholder")
    }

    func test_cancel_dismissesEditor() {
        navigateToTransactions()
        openEditor()

        app.buttons["Cancel"].firstMatch.tap()
        XCTAssertTrue(waitFor(app.navigationBars["Transactions"]), "Cancelling should dismiss the editor")
    }

    func test_editTransaction_saveDisabledUntilChanged() {
        navigateToTransactions()

        // Open the editor for an existing transaction by tapping its row.
        let transactionText = app.staticTexts["Weekly groceries"].firstMatch
        XCTAssertTrue(waitFor(transactionText, timeout: 10))
        transactionText.tap()
        XCTAssertTrue(waitFor(app.navigationBars["Edit Transaction"]))

        let saveButton = app.buttons.matching(identifier: "transactionEditor.saveButton").firstMatch
        XCTAssertTrue(waitFor(saveButton))
        XCTAssertFalse(saveButton.isEnabled, "Save should be disabled when nothing has changed")

        // Toggle the type — an unambiguous, still-valid change that flips the draft.
        let typePicker = app.segmentedControls.matching(identifier: "transactionEditor.typePicker").firstMatch
        XCTAssertTrue(waitFor(typePicker))
        typePicker.buttons["Income"].tap()
        XCTAssertTrue(saveButton.isEnabled, "Save should enable once the draft differs")
    }
}
