import XCTest

final class SettingsUITests: UITestCase {

    private func navigateToSettings() {
        // Settings is reached from the profile button in the nav bar, available on
        // every primary page (the app launches on Dashboard).
        let profile = app.buttons["settings.profileButton"].firstMatch
        XCTAssertTrue(waitFor(profile), "Profile button should be available in the nav bar")
        profile.tap()
        XCTAssertTrue(waitFor(app.navigationBars["Settings"]))
    }

    func test_settingsTab_loads() {
        navigateToSettings()
        // Version label should always appear.
        let versionLabel = app.staticTexts["Version"]
        XCTAssertTrue(waitFor(versionLabel), "Settings screen should show a Version row")
    }

    func test_themePicker_isVisible() {
        navigateToSettings()
        // SwiftUI Picker inside a Form/List renders as a navigation-link cell, not a UIPickerView.
        // Match by identifier across all element types.
        let themePicker = app.descendants(matching: .any).matching(identifier: "settings.themePicker").firstMatch
        XCTAssertTrue(waitFor(themePicker), "Theme picker should be visible in Settings")
    }

    func test_exitDemo_returnsToSignIn() {
        navigateToSettings()

        // In demo mode, the button is labelled "Exit Demo".
        let exitDemo = app.buttons.matching(identifier: "settings.exitDemoButton").firstMatch
        XCTAssertTrue(waitFor(exitDemo), "Exit Demo button should be visible in demo mode")
        exitDemo.tap()

        // After exiting demo, the app should return to a sign-in or launch screen.
        let signInView = app.buttons["Sign In"].firstMatch
        XCTAssertTrue(waitFor(signInView, timeout: 5), "Exiting demo should return to sign-in state")
    }
}
