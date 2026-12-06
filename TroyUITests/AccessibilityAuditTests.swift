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

    private func audit(_ screen: String) throws {
        // Dynamic Type doesn't exist on tvOS; everything else is checked.
        try app.performAccessibilityAudit(for: .all.subtracting(.dynamicType)) { issue in
            print("AUDIT \(screen): \(issue.auditType) \(issue.compactDescription) — \(issue.element?.debugDescription.prefix(200) ?? "no element")")
            return false
        }
    }
}
