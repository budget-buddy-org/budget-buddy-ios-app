import XCTest

class UITestCase: XCTestCase {
    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--uitesting-demo"]
        app.launch()
    }

    override func tearDownWithError() throws {
        app = nil
    }

    func tapTab(_ title: String) {
        app.tabBars.buttons[title].tap()
    }

    @discardableResult
    func waitFor(_ element: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        element.waitForExistence(timeout: timeout)
    }
}
