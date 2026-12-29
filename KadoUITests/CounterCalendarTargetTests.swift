import XCTest

/// End-to-end: the appearance preference changes the same recorded
/// day without a relaunch, survives a relaunch, and follows subsequent
/// counter progress. The test deliberately uses English for the
/// accessibility state string, not a localised date or habit name.
final class CounterCalendarTargetTests: KadoUITestCase {
    @MainActor
    func testCalendarTargetOptionChangesDisplayWithoutChangingLog() throws {
        // The focused Intel CI run hit the default 180-second watchdog.
        executionTimeAllowance = 360
        let app = launchApp(seedProduction: true)
        tapTab(.today, in: app)
        waitForTodayRows(in: app)
        let id = try XCTUnwrap(openCounterHabitDetail(in: app))

        stepCounter(in: app, to: 1)
        assertCalendarState("completed", in: app)
        capture(app, "counter-calendar-original")
        leaveHabitDetail(in: app)

        let toggle = openToggle(in: app)
        XCTAssertEqual(toggle.value as? String, "0")
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "1")
        goBack(in: app)
        reopenCounter(id, in: app)
        assertCalendarState("partial progress", in: app)
        capture(app, "counter-calendar-partial")
        leaveHabitDetail(in: app)

        app.terminate()
        let reopened = launchApp(resetState: false)
        reopenCounter(id, in: reopened)
        assertCalendarState("partial progress", in: reopened)
        let value = reopened.staticTexts[AccessibilityID.HabitDetail.quickLogValue]
        // The class's state assertion may have scrolled the calendar
        // down. Return to the top of the detail to see the raw total.
        for _ in 0..<4 {
            if value.exists && value.isHittable { break }
            reopened.swipeDown(velocity: .slow)
        }
        XCTAssertTrue(value.exists && value.isHittable)
        XCTAssertEqual(number(in: value), "1", "Changing the calendar did not change logged progress.")

        for next in 2...8 {
            stepCounter(in: reopened, to: next)
        }
        assertCalendarState("completed", in: reopened)
        capture(reopened, "counter-calendar-target-met")
    }

    @MainActor
    private func openToggle(in app: XCUIApplication) -> XCUIElement {
        tapTab(.settings, in: app)
        let appearance = app.descendants(matching: .any)[AccessibilityID.Settings.appearanceRow].firstMatch
        scrollTo(appearance, in: app)
        appearance.tap()
        let toggle = app.switches[AccessibilityID.Settings.counterCalendarTargetToggle].firstMatch
        scrollTo(toggle, in: app)
        scrollClearOfTabBar(toggle, in: app)
        return toggle
    }

    @MainActor
    private func reopenCounter(_ id: UUID, in app: XCUIApplication) {
        tapTab(.today, in: app)
        let row = app.descendants(matching: .any)["today.row.\(id.uuidString)"].firstMatch
        scrollTo(row, in: app)
        row.tap()
        XCTAssertTrue(app.buttons[AccessibilityID.HabitDetail.quickLogIncrement].waitForExistence(timeout: 10))
    }

    @MainActor
    private func stepCounter(in app: XCUIApplication, to count: Int) {
        let plus = app.buttons[AccessibilityID.HabitDetail.quickLogIncrement].firstMatch
        scrollTo(plus, in: app)
        plus.tap()
        let value = app.staticTexts[AccessibilityID.HabitDetail.quickLogValue]
        XCTAssertTrue(waited(for: value, toRead: "\(count)"), "The log should read \(count).")
    }

    @MainActor
    private func assertCalendarState(_ state: String, in app: XCUIApplication) {
        let day = Calendar.current.component(.day, from: .now)
        let cell = app.descendants(matching: .any)[AccessibilityID.HabitDetail.calendarDay(day)].firstMatch
        scrollTo(cell, in: app)
        let changed = expectation(for: NSPredicate(format: "label ENDSWITH %@", state), evaluatedWith: cell)
        wait(for: [changed], timeout: 5)
    }
}
