import XCTest

/// The chart follows quick-log mutations and the detail calendar's
/// month selection. The series' exact grouping is tested separately.
final class CounterHistoryChartTests: KadoUITestCase {
    @MainActor
    func testChartIncludesLatestCounterLogs() throws {
        let app = launchApp(devMode: true)
        tapTab(.today, in: app)
        waitForTodayRows(in: app)
        openCounterHabitDetail(in: app)

        // The seed records six units every other day and today starts
        // empty. Two taps must add two units to the displayed month,
        // whatever point in the calendar the simulator is at.
        let plus = app.buttons[AccessibilityID.HabitDetail.quickLogIncrement].firstMatch
        plus.tap()
        plus.tap()

        let total = app.staticTexts[AccessibilityID.HabitDetail.counterHistoryTotal]
        scrollTo(total, in: app)
        let amount = try XCTUnwrap(Int(total.label), "Expected an uncapped integer total.")
        XCTAssertEqual(amount % 6, 2)
        XCTAssertGreaterThanOrEqual(amount, 2)
        XCTAssertFalse(app.staticTexts[AccessibilityID.HabitDetail.counterHistoryEmpty].exists)
        capture(app, "counter-history-current-month")
    }

    @MainActor
    func testChartFollowsCalendarToAnEmptyMonth() {
        let app = launchApp(devMode: true)
        tapTab(.today, in: app)
        waitForTodayRows(in: app)
        openCounterHabitDetail(in: app)

        let previous = app.buttons[AccessibilityID.HabitDetail.previousMonthButton]
        scrollTo(previous, in: app)
        // Dev mode has at most 29 days of counter history, so three
        // months back is empty even around the shortest February.
        previous.tap()
        previous.tap()
        previous.tap()

        let empty = app.staticTexts[AccessibilityID.HabitDetail.counterHistoryEmpty]
        scrollTo(empty, in: app)
        XCTAssertEqual(app.staticTexts[AccessibilityID.HabitDetail.counterHistoryTotal].label, "0")
        capture(app, "counter-history-empty-month")
    }
}
