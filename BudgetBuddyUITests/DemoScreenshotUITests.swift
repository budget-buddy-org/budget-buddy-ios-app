import XCTest

final class DemoScreenshotUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor
    func testCaptureAllTabs() throws {
        let app = XCUIApplication()
        app.launchEnvironment["API_BASE_URL"] = "http://localhost"
        app.launchEnvironment["OIDC_ISSUER"] = "http://localhost:8085"
        app.launchEnvironment["OIDC_CLIENT_ID"] = "budget-buddy-native"
        app.launchEnvironment["OIDC_SCOPES"] = "openid profile email offline_access"
        app.launchEnvironment["CALLBACK_SCHEME"] = "budgetbuddy"
        app.launch()

        let demoButton = app.buttons["Explore Demo"]
        XCTAssertTrue(demoButton.waitForExistence(timeout: 30), "Explore Demo button not found")
        demoButton.tap()

        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 20), "Tab bar did not appear")

        let button = tabBar.buttons["Transactions"]
        if button.waitForExistence(timeout: 5) { button.tap() }
        _ = app.navigationBars["Transactions"].waitForExistence(timeout: 8)
        Thread.sleep(forTimeInterval: 1.5)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "Transactions"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
