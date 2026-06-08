import XCTest

final class CueUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testLaunches() {
        let app = XCUIApplication()
        app.launchEnvironment["CUE_UI_TESTING"] = "1"
        app.launch()
        XCTAssertEqual(app.state, .runningForeground)
        XCTAssertTrue(app.staticTexts["Cue UI Test Mode"].waitForExistence(timeout: 5))
        app.terminate()
    }
}
