import XCTest

/// Runs Apple's accessibility audit on each main screen, so the App Store accessibility claims stay true.
/// Needs the network: the screens show live Odysee content.
@MainActor
final class AccessibilityAuditTests: XCTestCase {
    private var remote: XCUIRemote { .shared }
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons.element(boundBy: 3).waitForExistence(timeout: 30), "Home never loaded")
    }

    func testHome() throws {
        remote.press(.down)
        try audit("Home")
    }

    func testSearchAndChannel() throws {
        remote.press(.right)
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        // Typing only reaches the field once focus is on the inline keyboard below it.
        remote.press(.down)
        field.typeText("scott manley")
        let channel = app.buttons["Scott Manley, channel"]
        XCTAssertTrue(channel.waitForExistence(timeout: 30), "Channel result never appeared")
        try audit("Search results")

        remote.press(.down)
        remote.press(.down)
        remote.press(.select)
        XCTAssertTrue(app.staticTexts["Scott Manley"].waitForExistence(timeout: 30))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Scott Manley'")).element(boundBy: 2).waitForExistence(timeout: 30))
        try audit("Channel page")
    }

    func testAbout() throws {
        remote.press(.right)
        remote.press(.right)
        XCTAssertTrue(app.staticTexts["Version 0.1.0 (1)"].waitForExistence(timeout: 10))
        remote.press(.down)
        try audit("About")
    }

    /// The guideline 1.2 flow App Review will try: report a video from the player, hide its channel, undo.
    /// (The same actions are in the long-press menu on every card, but the simulator can't long-press.)
    func testReportAndHide() throws {
        remote.press(.down)
        let card = app.buttons.matching(NSPredicate(format: "hasFocus == true AND label CONTAINS ', '")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10), "No video card took focus")
        remote.press(.select)

        let more = app.cells["More"]
        XCTAssertTrue(more.waitForExistence(timeout: 30), "Player controls never appeared")
        remote.press(.up)
        XCTAssertTrue(more.hasFocus)
        remote.press(.select)
        let report = app.descendants(matching: .any)["Report Video"]
        XCTAssertTrue(report.waitForExistence(timeout: 10), "More menu never opened")
        remote.press(.select)

        XCTAssertTrue(app.staticTexts["Report Video"].waitForExistence(timeout: 10), "Report screen never appeared")
        try audit("Report")

        // The report screen opens on its Hide button; hiding also leaves the player.
        let hide = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hide '")).firstMatch
        XCTAssertTrue(hide.hasFocus)
        let channel = String(hide.label.dropFirst("Hide ".count))
        remote.press(.select)
        XCTAssertTrue(app.buttons["About"].waitForExistence(timeout: 10))
        let fromChannel = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", ", \(channel),"))
        wait(for: [expectation(for: NSPredicate(format: "count == 0"), evaluatedWith: fromChannel)], timeout: 10)

        remote.press(.menu)
        remote.press(.right)
        remote.press(.right)
        let showAgain = app.buttons["Show 1 Hidden Channel Again"]
        XCTAssertTrue(showAgain.waitForExistence(timeout: 10))
        for _ in 0..<6 where !showAgain.hasFocus { remote.press(.down) }
        XCTAssertTrue(showAgain.hasFocus, "Couldn't reach the Show Again button")
        remote.press(.select)
        XCTAssertTrue(showAgain.waitForNonExistence(timeout: 10))
    }

    private func audit(_ screen: String) throws {
        // Dynamic Type doesn't exist on tvOS; everything else is checked.
        try app.performAccessibilityAudit(for: .all.subtracting(.dynamicType)) { issue in
            print("AUDIT \(screen): \(issue.auditType) \(issue.compactDescription) — \(issue.element?.debugDescription.prefix(200) ?? "no element")")
            return false
        }
    }
}
