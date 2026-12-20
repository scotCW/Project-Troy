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
        // Tests play videos nobody is watching: keep them quiet.
        app.launchArguments += ["-TroyMuted", "YES", "-TroyResetForTests", "YES"]
        if name.contains("testOdyseeOutage") { app.launchArguments += ["-TroySimulateOutage", "YES"] }
        app.launch()
        XCTAssertTrue(app.buttons.element(boundBy: 3).waitForExistence(timeout: 30), "Home never loaded")
    }

    func testHome() throws {
        remote.press(.down)
        try audit("Home")
    }

    func testSearchAndChannel() throws {
        goToTab("Search")
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        // Typing only reaches the field once focus is on the inline keyboard below it.
        remote.press(.down)
        field.typeText("scott manley")
        let channel = app.buttons["Scott Manley, channel"]
        XCTAssertTrue(channel.waitForExistence(timeout: 30), "Channel result never appeared")
        try audit("Search results")

        for _ in 0..<4 where !channel.hasFocus { remote.press(.down) }
        XCTAssertTrue(channel.hasFocus, "Couldn't reach the channel result")
        remote.press(.select)
        XCTAssertTrue(app.staticTexts["Scott Manley"].waitForExistence(timeout: 30))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Scott Manley'")).element(boundBy: 2).waitForExistence(timeout: 30))
        try audit("Channel page")
    }

    /// A video that plays to the end closes the player and goes back to its screen, with focus on Play.
    func testPlayerClosesAtEnd() throws {
        remote.press(.down)
        let card = app.buttons.matching(NSPredicate(format: "hasFocus == true AND label CONTAINS ', '")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10), "No video card took focus")
        // Each press of right skips ahead 10 seconds, so find a video under 15 minutes along the first row.
        func minutes(_ label: String) -> Int? {
            guard !label.contains("hour") else { return nil }
            return label.firstMatch(of: /, (\d+) minutes?$/).flatMap { Int($0.1) }
        }
        for _ in 0..<20 where (minutes(card.label) ?? .max) >= 15 { remote.press(.right) }
        guard let minutes = minutes(card.label), minutes < 15 else { throw XCTSkip("No video under 15 minutes in Home's first row") }
        remote.press(.select)
        let play = app.buttons["Play"]
        XCTAssertTrue(play.waitForExistence(timeout: 10), "Video detail never appeared")
        remote.press(.select)
        let more = app.cells["More"]
        XCTAssertTrue(more.waitForExistence(timeout: 30), "Player never started")

        // Skip to the end; checking only every 10 presses keeps it quick.
        for _ in 0..<(minutes + 1) where more.exists {
            for _ in 0..<6 { remote.press(.right) }
        }
        XCTAssertTrue(more.waitForNonExistence(timeout: 30), "The player didn't close at the end")
        wait(for: [expectation(for: NSPredicate(format: "hasFocus == true"), evaluatedWith: play)], timeout: 10)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Resume from'")).firstMatch.exists, "A finished video still offers Resume")
    }

    func testAbout() throws {
        goToTab("About")
        XCTAssertTrue(app.staticTexts["Version 0.2.3 (5)"].waitForExistence(timeout: 10))
        remote.press(.down)
        try audit("About")
    }

    /// The guideline 1.2 flow App Review will try: report a video from the player, hide its channel, undo.
    /// (The same actions are in the long-press menu on every card, but the simulator can't long-press.)
    func testReportAndHide() throws {
        try openFirstVideo()
        try audit("Video detail")
        remote.press(.select)  // Play (or Resume) has focus

        let more = app.cells["More"]
        XCTAssertTrue(more.waitForExistence(timeout: 30), "Player controls never appeared")
        remote.press(.up)
        XCTAssertTrue(more.hasFocus)
        remote.press(.select)
        let report = app.descendants(matching: .any)["Report Video"]
        XCTAssertTrue(report.waitForExistence(timeout: 10), "More menu never opened")
        remote.press(.select)

        let reportText = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Scan the code with your phone to report'")).firstMatch
        XCTAssertTrue(reportText.waitForExistence(timeout: 10), "Report screen never appeared")
        try audit("Report")

        // The report screen opens on its Hide button; hiding also leaves the player and the video's detail screen.
        let hide = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hide '")).firstMatch
        XCTAssertTrue(hide.hasFocus)
        let channel = String(hide.label.dropFirst("Hide ".count))
        remote.press(.select)
        XCTAssertTrue(app.buttons["About"].waitForExistence(timeout: 10))
        let fromChannel = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", ", \(channel),"))
        wait(for: [expectation(for: NSPredicate(format: "count == 0"), evaluatedWith: fromChannel)], timeout: 10)

        goToTab("Settings")
        // Settings lists each hidden channel.
        let showAgain = app.buttons["Show \(channel)"]
        XCTAssertTrue(showAgain.waitForExistence(timeout: 10))
        for _ in 0..<30 where !showAgain.hasFocus { remote.press(.down) }
        XCTAssertTrue(showAgain.hasFocus, "Couldn't reach the Show button in Settings")
        try audit("Settings with a hidden channel")
        remote.press(.select)
        XCTAssertTrue(showAgain.waitForNonExistence(timeout: 10))
    }

    /// Watch 40 seconds, leave, and the video offers Resume and shows up in Continue Watching; Settings clears it again.
    func testResume() throws {
        try openFirstVideo()
        remote.press(.select)
        XCTAssertTrue(app.cells["More"].waitForExistence(timeout: 30), "Player never started")
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "watching")], timeout: 40)

        let resume = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Resume from'")).firstMatch
        // The detail screen updates underneath the player, so wait for focus, not existence.
        // The first Menu press may only hide the player's controls.
        for _ in 0..<3 where !resume.hasFocus {
            remote.press(.menu)
            _ = XCTWaiter.wait(for: [XCTestExpectation(description: "closing")], timeout: 3)
        }
        XCTAssertTrue(resume.hasFocus, "Resume button doesn't have focus after leaving the player")
        XCTAssertTrue(app.buttons["Start Over"].exists)

        remote.press(.menu)
        // The new row is above the one the video came from: move up to it.
        XCTAssertTrue(app.buttons["Home"].waitForExistence(timeout: 10))
        remote.press(.up)
        XCTAssertTrue(app.staticTexts["Continue Watching"].waitForExistence(timeout: 10), "No Continue Watching row")
        try audit("Continue Watching")
        let leftLabel = app.buttons.matching(NSPredicate(format: "label CONTAINS ' left'")).firstMatch
        XCTAssertTrue(leftLabel.exists, "Card doesn't say how much is left")

        goToTab("Settings")
        let clear = app.buttons["Clear Watch History"]
        XCTAssertTrue(clear.waitForExistence(timeout: 10))
        for _ in 0..<30 where !clear.hasFocus { remote.press(.down) }
        XCTAssertTrue(clear.hasFocus, "Couldn't reach Clear Watch History")
        try audit("Settings with history")
        remote.press(.select)
        let confirm = app.alerts.buttons["Clear Watch History"].exists ? app.alerts.buttons["Clear Watch History"] : app.buttons.matching(NSPredicate(format: "label == 'Clear Watch History'")).element(boundBy: 1)
        XCTAssertTrue(confirm.waitForExistence(timeout: 10), "No confirmation")
        for _ in 0..<3 where !confirm.hasFocus { remote.press(.up) }
        remote.press(.select)
        XCTAssertTrue(app.buttons["Clear Watch History"].waitForNonExistence(timeout: 10), "History wasn't cleared")
    }

    /// Settings → Home Screen Rows: pick a row up and move it, turn it off (Home drops it), move it from its menu, turn everything off, then reset.
    func testHomeLayout() throws {
        try openHomeScreenSettings()
        let rowButtons = app.buttons.matching(NSPredicate(format: "label ENDSWITH ', on' OR label ENDSWITH ', off'"))
        XCTAssertTrue(rowButtons.element(boundBy: 2).waitForExistence(timeout: 10), "No Home rows in Settings")
        // The second row: the first category after Continue Watching.
        let row = rowButtons.element(boundBy: 1)
        let name = String(row.label.dropLast(", on".count))
        for _ in 0..<6 where !row.hasFocus { remote.press(.down) }
        XCTAssertTrue(row.hasFocus, "Couldn't reach the \(name) row")
        try audit("Settings, Home Screen")

        // Move picks the row up; swipes move it, not the focus; select puts it down.
        choose("Move")
        let moving = app.buttons["Moving \(name)"]
        XCTAssertTrue(moving.waitForExistence(timeout: 5), "\(name) wasn't picked up")
        XCTAssertTrue(moving.hasFocus, "The row being moved doesn't have focus")
        try audit("Settings, moving a row")
        remote.press(.down)
        remote.press(.down)
        remote.press(.up)
        XCTAssertTrue(moving.hasFocus, "Focus left the row being moved")
        let allRows = app.buttons.matching(NSPredicate(format: "label ENDSWITH ', on' OR label ENDSWITH ', off' OR label BEGINSWITH 'Moving '"))
        XCTAssertEqual(allRows.element(boundBy: 2).label, "Moving \(name)", "\(name) didn't move down one place")
        // Past the top, swiping up stays on the row rather than going to the tab bar.
        for _ in 0..<4 { remote.press(.up) }
        XCTAssertTrue(moving.hasFocus, "Focus left the row being moved at the top")
        XCTAssertEqual(allRows.element(boundBy: 0).label, "Moving \(name)", "\(name) didn't reach the top")
        remote.press(.select)
        let placed = app.buttons["\(name), on"]
        XCTAssertTrue(placed.waitForExistence(timeout: 5), "\(name) wasn't put down")
        XCTAssertTrue(placed.hasFocus)
        XCTAssertEqual(rowButtons.element(boundBy: 0).label, "\(name), on")

        choose("Turn Off")
        XCTAssertTrue(app.buttons["\(name), off"].waitForExistence(timeout: 5), "\(name) wasn't turned off")

        goToTab("Home")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label != %@", name)).firstMatch.waitForExistence(timeout: 30))
        XCTAssertFalse(app.staticTexts[name].exists, "Home still shows \(name)")

        try openHomeScreenSettings()
        let offRow = app.buttons["\(name), off"]
        for _ in 0..<6 where !offRow.hasFocus { remote.press(.down) }
        choose("Move Down")
        XCTAssertTrue(rowButtons.element(boundBy: 1).label.hasPrefix(name), "\(name) didn't move down")

        let allOff = app.buttons["Turn All Off"]
        let reset = app.buttons["Reset"]
        let layoutButtons = app.buttons.matching(NSPredicate(format: "hasFocus == true AND label IN {'Turn All Off', 'Turn All On', 'Reset'}")).firstMatch
        // Moving down from the rows lands on whichever of the three buttons sits below.
        for _ in 0..<30 where !layoutButtons.exists { remote.press(.down) }
        for _ in 0..<3 where !allOff.hasFocus { remote.press(.left) }
        XCTAssertTrue(allOff.hasFocus, "Couldn't reach Turn All Off")
        remote.press(.select)
        XCTAssertTrue(app.buttons["Continue Watching, off"].waitForExistence(timeout: 5), "Turn All Off didn't")

        goToTab("Home")
        XCTAssertTrue(app.staticTexts["Home Is Empty"].waitForExistence(timeout: 10), "Home isn't empty with every row off")
        try audit("Home, every row off")

        try openHomeScreenSettings()
        for _ in 0..<30 where !layoutButtons.exists { remote.press(.down) }
        for _ in 0..<3 where !reset.hasFocus { remote.press(.right) }
        XCTAssertTrue(reset.hasFocus, "Couldn't reach Reset")
        choose("Reset Home")
        XCTAssertTrue(app.buttons["\(name), on"].waitForExistence(timeout: 5))
        XCTAssertTrue(rowButtons.element(boundBy: 0).label.hasPrefix("Continue Watching"), "Reset didn't restore the order")
    }

    /// Settings → Watch History: turn recording off; then Erase All Data puts it back on.
    func testRecordingAndEraseAll() throws {
        goToTab("Settings")
        let recording = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Record Watch History'")).firstMatch
        XCTAssertTrue(recording.waitForExistence(timeout: 10), "No Record Watch History switch")
        for _ in 0..<30 where !recording.hasFocus { remote.press(.down) }
        XCTAssertTrue(recording.hasFocus, "Couldn't reach Record Watch History")
        remote.press(.select)
        let notRecording = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "isn't recording")).firstMatch
        XCTAssertTrue(notRecording.waitForExistence(timeout: 5), "Turning recording off didn't")

        try eraseAllData(audit: "Settings, recording off")
        XCTAssertTrue(notRecording.waitForNonExistence(timeout: 10), "Erase All Data didn't turn recording back on")
    }

    /// Odysee first failed 7 hours ago and fails again (every request goes to an address that never resolves):
    /// Home and Search say it may have shut down, Try Again doesn't hide that while it still fails,
    /// and Erase All Data forgets the first failure.
    func testOdyseeOutage() throws {
        let notice = app.staticTexts["Odysee May Have Shut Down"]
        XCTAssertTrue(notice.waitForExistence(timeout: 30), "No shutdown notice on Home")
        let tryAgain = app.buttons["Try Again"]
        for _ in 0..<3 where !tryAgain.hasFocus { remote.press(.down) }
        XCTAssertTrue(tryAgain.hasFocus, "Couldn't reach Try Again")
        try audit("Odysee may have shut down")
        remote.press(.select)
        XCTAssertTrue(notice.waitForExistence(timeout: 30), "The notice went away while Odysee still fails")

        goToTab("Search")
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        remote.press(.down)
        field.typeText("news")
        XCTAssertTrue(notice.waitForExistence(timeout: 30), "No shutdown notice in Search")

        goToTab("Settings")
        try eraseAllData(audit: nil)
        goToTab("Home")
        XCTAssertTrue(app.staticTexts["Odysee isn't responding"].waitForExistence(timeout: 10), "Erase All Data didn't forget the first failure")
        XCTAssertFalse(notice.exists)
    }

    /// From Settings: Erase All Data, then confirm.
    private func eraseAllData(audit screen: String?) throws {
        let erase = app.buttons["Erase All Data"]
        for _ in 0..<40 where !erase.hasFocus { remote.press(.down) }
        XCTAssertTrue(erase.hasFocus, "Couldn't reach Erase All Data")
        if let screen { try audit(screen) }
        remote.press(.select)
        // The dialog is a sheet with Cancel focused and Erase All Data beside it.
        let confirm = app.sheets.buttons["Erase All Data"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 10), "No confirmation")
        for direction in [XCUIRemote.Button.right, .left, .down, .up] {
            for _ in 0..<3 where !confirm.hasFocus { remote.press(direction) }
        }
        XCTAssertTrue(confirm.hasFocus, "Couldn't reach the confirmation")
        remote.press(.select)
        _ = confirm.waitForNonExistence(timeout: 5)
    }

    /// Opens the focused button's menu and selects one of its choices.
    private func choose(_ choice: String) {
        remote.press(.select)
        let button = app.buttons.matching(NSPredicate(format: "label == %@", choice)).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), "No \(choice) in the menu")
        // Menus stack their choices; an alert with a message puts them side by side.
        for direction in [XCUIRemote.Button.down, .up, .right, .left] {
            for _ in 0..<6 where !button.hasFocus { remote.press(direction) }
        }
        XCTAssertTrue(button.hasFocus, "Couldn't reach \(choice)")
        remote.press(.select)
        _ = button.waitForNonExistence(timeout: 5)
    }

    /// Moves focus up to the tab bar (Menu, but only while it doesn't have focus: Menu there leaves the app) and onto a tab.
    /// Settings → Home Screen Rows, which has a screen of its own.
    private func openHomeScreenSettings() throws {
        goToTab("Settings")
        let link = app.buttons["Home Screen Rows"]
        XCTAssertTrue(link.waitForExistence(timeout: 10), "No Home Screen Rows in Settings")
        for _ in 0..<6 where !link.hasFocus { remote.press(.down) }
        XCTAssertTrue(link.hasFocus, "Couldn't reach Home Screen Rows")
        try audit("Settings")
        remote.press(.select)
    }

    private func goToTab(_ name: String) {
        let tabs = app.tabBars.buttons
        let focusedTab = tabs.matching(NSPredicate(format: "hasFocus == true")).firstMatch
        for _ in 0..<4 where !focusedTab.exists {
            remote.press(.menu)
            _ = focusedTab.waitForExistence(timeout: 2)
        }
        XCTAssertTrue(focusedTab.exists, "Couldn't reach the tab bar")
        for _ in 0..<3 { remote.press(.left) }
        for _ in 0..<4 where !tabs[name].hasFocus { remote.press(.right) }
        XCTAssertTrue(tabs[name].hasFocus, "Couldn't reach the \(name) tab")
    }

    /// Selects the first Home card and waits for its detail screen.
    private func openFirstVideo() throws {
        remote.press(.down)
        let card = app.buttons.matching(NSPredicate(format: "hasFocus == true AND label CONTAINS ', '")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10), "No video card took focus")
        remote.press(.select)
        XCTAssertTrue(app.buttons["Report Video"].waitForExistence(timeout: 10), "Video detail never appeared")
    }

    private func audit(_ screen: String) throws {
        // Dynamic Type doesn't exist on tvOS; everything else is checked.
        try app.performAccessibilityAudit(for: .all.subtracting(.dynamicType)) { issue in
            print("AUDIT \(screen): \(issue.auditType) \(issue.compactDescription) — \(issue.element?.debugDescription.prefix(200) ?? "no element")")
            return false
        }
    }
}
