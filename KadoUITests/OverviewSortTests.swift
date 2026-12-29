import XCTest

/// Keep the sort a view-only choice, using the same displayed score as
/// the metrics chip, without changing Today's manual order or editing.
final class OverviewSortTests: KadoUITestCase {
    @MainActor
    func testScoreSortAndRestoreManualOrderWithoutChangingToday() throws {
        let app = launchApp(seedProduction: true, seedForScreenshots: true)
        tapTab(.today, in: app)
        waitForTodayRows(in: app)
        let originalToday = todayOrder(in: app)
        XCTAssertGreaterThan(originalToday.count, 1)

        tapTab(.overview, in: app)
        let manual = try overviewRows(in: app)
        let expected = manual.sorted { $0.score > $1.score }.map(\.id)
        XCTAssertNotEqual(expected, manual.map(\.id), "Fixture should exercise a real reorder.")

        choose("Highest score first", in: app)
        XCTAssertEqual(try overviewRows(in: app).map(\.id), expected)
        capture(app, "overview-highest-score-first")

        tapTab(.today, in: app)
        waitForTodayRows(in: app)
        XCTAssertEqual(todayOrder(in: app), originalToday, "Only Overview should change order.")

        tapTab(.overview, in: app)
        choose("Manual order", in: app)
        XCTAssertEqual(try overviewRows(in: app).map(\.id), manual.map(\.id))
    }

    @MainActor
    func testScoreSortPreferenceSurvivesRelaunch() throws {
        let app = launchApp(seedProduction: true, seedForScreenshots: true)
        tapTab(.overview, in: app)
        let manual = try overviewRows(in: app)
        let expected = manual.sorted { $0.score > $1.score }.map(\.id)
        choose("Highest score first", in: app)
        XCTAssertEqual(try overviewRows(in: app).map(\.id), expected)
        app.terminate()

        // Preserve the throwaway store and local choice, without reseeding.
        let reopened = launchApp(resetState: false)
        tapTab(.overview, in: reopened)
        XCTAssertEqual(try overviewRows(in: reopened).map(\.id), expected)
    }

    @MainActor
    func testScoreSortedOverviewPopoverStillUpdatesAfterTwoTaps() throws {
        let app = launchApp(devMode: true)
        tapTab(.today, in: app)
        waitForTodayRows(in: app)
        let habitID = try XCTUnwrap(openCounterHabitDetail(in: app))
        leaveHabitDetail(in: app)

        tapTab(.overview, in: app)
        choose("Highest score first", in: app)
        let cell = app.buttons[AccessibilityID.Overview.cell(habitID, daysAgo: 0)]
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        scrollTo(cell, in: app)
        cell.tap()
        let value = app.staticTexts[AccessibilityID.DayEdit.value]
        XCTAssertTrue(value.waitForExistence(timeout: 10))
        XCTAssertEqual(number(in: value), "0")
        tapDayEditIncrement(in: app)
        tapDayEditIncrement(in: app)
        XCTAssertTrue(waited(for: value, toRead: "2"))
        capture(app, "overview-score-sort-edit-two-taps")
    }

    @MainActor
    private func choose(_ title: String, in app: XCUIApplication) {
        let menu = app.buttons[AccessibilityID.Overview.sortMenu].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        menu.tap()
        // Picker menu actions use their visible titles. The test launch
        // pins English; the trigger itself has a stable accessibility ID.
        let option = app.buttons[title].firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        option.tap()
    }

    @MainActor
    private func overviewRows(in app: XCUIApplication) throws -> [(id: String, score: Int)] {
        let labels = app.staticTexts.matching(NSPredicate(format:
            "identifier BEGINSWITH %@", "overview.label."
        ))
        XCTAssertTrue(labels.firstMatch.waitForExistence(timeout: 10))
        // Snapshot each XCTest property once. Re-reading XCUIElement.frame
        // inside a sort comparator repeatedly queries the live hierarchy.
        let sortedLabels = labels.allElementsBoundByIndex
            .map { (id: $0.identifier, midY: $0.frame.midY) }
            .sorted { $0.midY < $1.midY }
        let scores = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "[0-9]+%"))
            .allElementsBoundByIndex
            .map { (label: $0.label, midY: $0.frame.midY) }
            .sorted { $0.midY < $1.midY }
        XCTAssertEqual(sortedLabels.count, 6, "All six authored fixture rows should be present.")
        XCTAssertEqual(scores.count, sortedLabels.count, "Each row should expose its score.")
        return try zip(sortedLabels, scores).map { label, score in
            XCTAssertEqual(label.midY, score.midY, accuracy: 3,
                           "The percentage must be alongside the row it identifies.")
            let number = try XCTUnwrap(Int(score.label.dropLast()))
            return (label.id, number)
        }
    }

    @MainActor
    private func todayOrder(in app: XCUIApplication) -> [String] {
        // The List cell and its content can carry the same identifier.
        var seen = Set<String>()
        return todayRows(in: app).allElementsBoundByIndex
            .map { (id: $0.identifier, midY: $0.frame.midY) }
            .sorted { $0.midY < $1.midY }
            .map(\.id)
            .filter { seen.insert($0).inserted }
    }
}
