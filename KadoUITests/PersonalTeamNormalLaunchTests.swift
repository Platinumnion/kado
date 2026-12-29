import Foundation
import XCTest

/// QA-only, staged Personal Team app. Never call launchApp(): that
/// redirects to UITestSupport's throwaway store and could mask an actual
/// cold-launch failure in the entitled/local production path.
final class PersonalTeamNormalLaunchTests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // Intentionally independent of KadoUITestCase and its seeded launch path.
    @MainActor
    private func tapTab(_ tab: AccessibilityID.Tab, in app: XCUIApplication) {
        let bar = app.tabBars.firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 10), "Expected compact iPhone tabs")
        bar.buttons.element(boundBy: tab.rawValue).tap()
    }

    @MainActor
    private func createHabit(named habitName: String, in app: XCUIApplication) {
        let new = app.buttons[AccessibilityID.Today.newHabitButton].firstMatch
        XCTAssertTrue(new.waitForExistence(timeout: 10))
        new.tap()
        let field = app.textFields[AccessibilityID.NewHabit.nameField].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText(habitName)
        let save = app.buttons[AccessibilityID.NewHabit.saveButton].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        save.tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 10))
    }

    @MainActor
    private func todayRows(in app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "today.row."))
    }

    @MainActor
    private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<8 {
            if element.exists && element.isHittable { return }
            app.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(element.exists && element.isHittable, "Could not scroll to the calendar control")
    }

    @MainActor
    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // Permit only an actual, explicitly identified iOS privacy alert for this
    // disposable app and the synthetic simulator clipboard seeded by CI.
    @MainActor
    private func allowSyntheticPasteIfPrompted(in owner: XCUIApplication) -> Bool {
        let title = NSPredicate(format: "label CONTAINS[cd] %@ AND label CONTAINS[c] %@",
                                "Kadō QA", "would like to paste")
        let matchingAlerts = owner.alerts.containing(title)
        guard matchingAlerts.count == 1 else { return false }
        let alert = matchingAlerts.firstMatch
        let allow = alert.buttons["Allow Paste"].firstMatch
        let deny = alert.buttons["Don't Allow Paste"].firstMatch
        guard allow.exists && allow.isHittable && deny.exists else { return false }
        print("Accepting the identified simulator synthetic-data paste prompt.")
        allow.tap()
        return true
    }

    @MainActor
    func testColdLocalLaunchEditAndReopenRealStore() {
        // Intel CI cold launch and real store reopen need a longer per-case allowance.
        executionTimeAllowance = 600
        let app = XCUIApplication(bundleIdentifier: "io.github.platinumnion.kado.personalteam")
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        tapTab(.settings, in: app)
        let localOnly = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Local QA data only · iCloud sync unavailable"))
            .firstMatch
        XCTAssertTrue(localOnly.waitForExistence(timeout: 10), "Staged build must report its actual local mode.")

        // A fresh simulator contains synthetic QA data only. The unique name
        // avoids false success if an interrupted prior test left a record.
        let habitName = "Local QA walk " + String(UUID().uuidString.prefix(8))
        tapTab(.today, in: app)
        createHabit(named: habitName, in: app)
        let row = todayRows(in: app).matching(NSPredicate(format: "label CONTAINS %@", habitName)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        let identifier = row.identifier
        XCTAssertTrue(identifier.hasPrefix("today.row."))
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5)).tap()
        let edit = app.buttons[AccessibilityID.HabitDetail.editButton].firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 10))
        edit.tap()

        // Editing an empty optional description avoids unreliable selection
        // and deletion of typed text, while still exercising a real update.
        let description = app.descendants(matching: .any)
            .matching(identifier: AccessibilityID.NewHabit.descriptionField).firstMatch
        XCTAssertTrue(description.waitForExistence(timeout: 10))
        // A button fallback must be newly presented by the editing gesture,
        // never an unrelated pre-existing app control.
        let pasteButtons = app.buttons.matching(NSPredicate(format: "label == %@", "Paste"))
        let hadPasteButton = pasteButtons.firstMatch.exists
        description.tap()
        let savedDescription = "Saved in the local QA store"
        // The preceding Intel runs dropped most characters before Save.
        // CI places only this literal on the selected simulator's pasteboard.
        // Exercise the real editor through the system's visible Paste action,
        // never by setting model state or invoking a production test hook.
        description.press(forDuration: 1.0)
        let menuItems = app.menuItems.matching(NSPredicate(format: "label == %@", "Paste"))
        let menuItem = menuItems.firstMatch
        if menuItem.waitForExistence(timeout: 5) {
            guard menuItems.count == 1 && menuItem.isHittable else {
                capture(app, "local-normal-launch-paste-menu-unavailable")
                XCTFail("Expected a single hittable system Paste menu item.")
                return
            }
            menuItem.tap()
        } else {
            // UIKit may expose its edit-menu action as a button in this
            // runtime. Accept only the unique visible, exactly named action.
            let pasteButton = pasteButtons.firstMatch
            guard !hadPasteButton, pasteButton.waitForExistence(timeout: 10),
                  pasteButtons.count == 1, pasteButton.isHittable else {
                capture(app, "local-normal-launch-paste-menu-unavailable")
                XCTFail("No unambiguous system Paste action appeared after the editor long press.")
                return
            }
            pasteButton.tap()
        }

        let fullDescription = NSPredicate(format: "value == %@", savedDescription)
        let entered = XCTNSPredicateExpectation(predicate: fullDescription, object: description)
        if XCTWaiter.wait(for: [entered], timeout: 15) != .completed,
           description.value as? String != savedDescription {
            // A real user-initiated Paste should normally avoid an alert.
            // If an explicit paste permission sheet appears, recognize only
            // this app's matching title and both expected choices.
            let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
            guard allowSyntheticPasteIfPrompted(in: app) || allowSyntheticPasteIfPrompted(in: springboard) else {
                capture(app, "local-normal-launch-paste-input-incomplete")
                XCTFail("The full description was not pasted and no matching paste permission prompt was present.")
                return
            }
            let afterPermission = XCTNSPredicateExpectation(predicate: fullDescription, object: description)
            XCTAssertEqual(XCTWaiter.wait(for: [afterPermission], timeout: 20), .completed,
                           "The complete description must be present in the field before Save.")
        }
        XCTAssertEqual(description.value as? String, savedDescription,
                       "Pre-save field value must match the complete intended description.")
        app.buttons[AccessibilityID.NewHabit.saveButton].firstMatch.tap()
        XCTAssertTrue(description.waitForNonExistence(timeout: 10))
        let displayed = app.staticTexts[AccessibilityID.HabitDetail.descriptionText].firstMatch
        XCTAssertTrue(displayed.waitForExistence(timeout: 10))
        XCTAssertEqual(displayed.label, savedDescription)
        capture(app, "local-normal-launch-edited")

        app.terminate()
        app.launch()
        tapTab(.today, in: app)
        let reopened = app.descendants(matching: .any)
            .matching(identifier: identifier).firstMatch
        XCTAssertTrue(reopened.waitForExistence(timeout: 10), "The same persistent habit ID must survive a process restart.")
        XCTAssertTrue(reopened.label.contains(habitName))
        reopened.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5)).tap()
        XCTAssertTrue(displayed.waitForExistence(timeout: 10))
        XCTAssertEqual(displayed.label, savedDescription)
        capture(app, "local-normal-launch-reopened")
    }

    @MainActor
    func testHistoricalBinaryLogSurvivesNormalRelaunch() {
        let app = XCUIApplication(bundleIdentifier: "io.github.platinumnion.kado.personalteam")
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        tapTab(.today, in: app)
        let habitName = "Local history " + String(UUID().uuidString.prefix(8))
        createHabit(named: habitName, in: app)
        let row = todayRows(in: app).matching(NSPredicate(format: "label CONTAINS %@", habitName)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        let identifier = row.identifier
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5)).tap()

        let calendar = Calendar.current
        let now = calendar.startOfDay(for: .now)
        guard let day = calendar.date(byAdding: .day, value: -1, to: now) else {
            return XCTFail("Could not derive previous calendar day")
        }
        openPastDay(day, in: app)
        let toggle = app.buttons[AccessibilityID.DayEdit.toggle].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertEqual(toggle.label, "Mark as done")
        toggle.tap()
        XCTAssertTrue(toggle.waitForNonExistence(timeout: 10))
        app.terminate()
        app.launch()
        tapTab(.today, in: app)
        let reopened = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        XCTAssertTrue(reopened.waitForExistence(timeout: 10))
        reopened.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5)).tap()
        openPastDay(day, in: app)
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertEqual(toggle.label, "Mark as not done", "Historical completion must persist in the actual local store.")
        capture(app, "local-normal-history-reopened")
    }

    @MainActor
    private func openPastDay(_ day: Date, in app: XCUIApplication) {
        let calendar = Calendar.current
        if !calendar.isDate(day, equalTo: .now, toGranularity: .month) {
            let previous = app.buttons[AccessibilityID.HabitDetail.previousMonthButton].firstMatch
            scrollTo(previous, in: app)
            previous.tap()
        }
        let cell = app.descendants(matching: .any)[AccessibilityID.HabitDetail.calendarDay(calendar.component(.day, from: day))]
        scrollTo(cell, in: app)
        cell.tap()
    }
}
