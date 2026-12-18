import XCTest

/// Checks what only the running app can show: which way pages turn, that the interface
/// reads right to left, and that the verse sheet opens.
final class ReaderUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ arguments: String...) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-whats_new_seen", "2.0", "-verse_hint_count", "99"] + arguments
        app.launch()
        return app
    }

    /// The page shown in the footer, read from its label ("الصفحة ٣").
    private func shownPage(_ app: XCUIApplication) -> Int? {
        let indicator = app.descendants(matching: .any)["page-indicator"]
        guard indicator.waitForExistence(timeout: 10) else { return nil }
        let digits = indicator.label.unicodeScalars.compactMap { scalar -> Character? in
            switch scalar.value {
            case 0x0660...0x0669: return Character(String(scalar.value - 0x0660))
            case 0x30...0x39: return Character(scalar)
            default: return nil
            }
        }
        return Int(String(digits))
    }

    private func waitForPage(_ page: Int, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let deadline = Date().addingTimeInterval(5)
        while Date() < deadline {
            if shownPage(app) == page { return }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        XCTFail("Expected page \(page), shown \(String(describing: shownPage(app)))", file: file, line: line)
    }

    /// Like a printed mushaf, the next page lies on the left: a swipe to the right brings it in.
    func testNextPageIsOnTheLeft() {
        let app = launch("-open_page", "3")
        waitForPage(3, in: app)
        app.swipeRight()
        waitForPage(4, in: app)
        app.swipeLeft()
        waitForPage(3, in: app)
        app.swipeLeft()
        waitForPage(2, in: app)
    }

    /// The reader's bar reads right to left: home on the right, the menu on the left.
    func testReaderBarIsRightToLeft() {
        let app = launch("-open_page", "50")
        let home = app.buttons["الرئيسية"]
        let menu = app.buttons["قائمة القارئ"]
        XCTAssertTrue(home.waitForExistence(timeout: 10))
        XCTAssertTrue(menu.exists)
        XCTAssertGreaterThan(home.frame.midX, menu.frame.midX)
    }

    /// Opening a verse's sheet keeps the app running and shows its actions.
    func testVerseSheetOpens() {
        let app = launch("-open_verse", "2:255")
        XCTAssertTrue(app.staticTexts["التفسير"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.state, .runningForeground)
    }
}
