import XCTest

/// A habit description is separate from the daily completion note.
/// Drive the real form and detail via accessibility IDs, without
/// context menus or assumptions about compact versus split navigation.
final class HabitDescriptionTests: KadoUITestCase {
    private let habitName = "Morning walk"
    private let originalDescription = "Leave the phone at home"

    @MainActor
    func testDescriptionSurvivesCreationAndRelaunch() {
        let app = launchApp(suppressNameAutoFocus: true)
        createDescribedHabit(in: app)
        openDetail(in: app)
        assertDescription(originalDescription, in: app)
        capture(app, "habit-description-created")

        app.terminate()
        let reopened = launchApp(resetState: false, suppressNameAutoFocus: true)
        openDetail(in: reopened)
        assertDescription(originalDescription, in: reopened)
    }

    @MainActor
    func testDescriptionEditCancelAndClear() {
        let app = launchApp(suppressNameAutoFocus: true)
        createDescribedHabit(in: app)
        openDetail(in: app)
        assertDescription(originalDescription, in: app)

        var field = openEdit(in: app)
        XCTAssertEqual(field.value as? String, originalDescription)
        field.tap()
        field.typeText("draft")
        app.buttons[AccessibilityID.NewHabit.cancelButton].firstMatch.tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 10))
        assertDescription(originalDescription, in: app)

        field = openEdit(in: app)
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.80)).tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: originalDescription.count))
        field.typeText("Take the park route")
        saveForm(in: app)
        assertDescription("Take the park route", in: app)
        capture(app, "habit-description-edited")

        field = openEdit(in: app)
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.80)).tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: "Take the park route".count))
        saveForm(in: app)
        XCTAssertTrue(app.staticTexts[AccessibilityID.HabitDetail.descriptionText]
            .waitForNonExistence(timeout: 10), "Cleared description should not occupy the detail screen.")
    }

    @MainActor
    private func createDescribedHabit(in app: XCUIApplication) {
        tapTab(.today, in: app)
        app.buttons[AccessibilityID.Today.newHabitButton].firstMatch.tap()
        let nameField = app.textFields[AccessibilityID.NewHabit.nameField].firstMatch
        XCTAssertTrue(nameField.waitForExistence(timeout: 10))
        nameField.tap()
        nameField.typeText(habitName)
        let field = descriptionField(in: app)
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText(originalDescription)
        saveForm(in: app)
    }

    @MainActor
    private func openDetail(in app: XCUIApplication) {
        waitForTodayRows(in: app)
        let row = todayRows(in: app).firstMatch
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons[AccessibilityID.HabitDetail.editButton].firstMatch.waitForExistence(timeout: 10))
    }

    @MainActor
    private func assertDescription(_ expected: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let text = app.staticTexts[AccessibilityID.HabitDetail.descriptionText].firstMatch
        let match = NSPredicate(format: "exists == true AND label == %@", expected)
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: match, object: text)], timeout: 10),
                       .completed, file: file, line: line)
    }

    @MainActor
    private func descriptionField(in app: XCUIApplication) -> XCUIElement {
        // A multiline TextField is exposed as either a text view or a
        // text field depending on the runtime.
        app.descendants(matching: .any).matching(identifier: AccessibilityID.NewHabit.descriptionField).firstMatch
    }

    @MainActor
    private func openEdit(in app: XCUIApplication) -> XCUIElement {
        app.buttons[AccessibilityID.HabitDetail.editButton].firstMatch.tap()
        let field = descriptionField(in: app)
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        return field
    }

    @MainActor
    private func saveForm(in app: XCUIApplication) {
        let save = app.buttons[AccessibilityID.NewHabit.saveButton].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        save.tap()
        XCTAssertTrue(app.textFields[AccessibilityID.NewHabit.nameField].firstMatch.waitForNonExistence(timeout: 10))
    }
}
