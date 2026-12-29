import UIKit
import XCTest

final class HabitIconPickerTests: KadoUITestCase {
    private typealias Form = AccessibilityID.NewHabit
    private let emoji = "👩🏽‍💻"

    @MainActor
    func testCreateAndShowEmojiAcrossRelaunch() throws {
        var app = launchApp()
        newHabit(in: app)
        let save = app.buttons[Form.saveButton]
        let field = chooseEmoji(in: app)
        XCTAssertFalse(save.isEnabled)
        XCTAssertFalse(field.label.isEmpty)
        field.tap()
        field.typeText("12")
        XCTAssertFalse(save.isEnabled)
        app.buttons[Form.clearEmoji].tap()
        pasteEmoji(into: field, in: app)
        capture(app, "emoji-picker")
        save.tap()
        let row = todayRows(in: app).matching(NSPredicate(format: "label CONTAINS %@", emoji)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        let id = try XCTUnwrap(UUID(uuidString: String(row.identifier.dropFirst("today.row.".count))))
        app.terminate()

        app = launchApp(resetState: false)
        let saved = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier == %@ AND label CONTAINS %@", AccessibilityID.Today.row(id), emoji
        )).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 10))
        capture(app, "emoji-today")
        saved.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.5)).tap()
        let icon = app.staticTexts[AccessibilityID.HabitDetail.icon]
        XCTAssertTrue(icon.waitForExistence(timeout: 10))
        XCTAssertEqual(icon.label, emoji)
        capture(app, "emoji-detail")
        leaveHabitDetail(in: app)

        tapTab(.overview, in: app)
        XCTAssertTrue(app.staticTexts[AccessibilityID.Overview.habitLabel(id)].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts[emoji].firstMatch.exists)
        capture(app, "emoji-overview")
        app.buttons[AccessibilityID.Overview.cell(id, daysAgo: 0)].tap()
        XCTAssertTrue(app.buttons[AccessibilityID.DayEdit.toggle].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts[AccessibilityID.DayEdit.icon].label, emoji)
        capture(app, "emoji-popover")
        app.terminate()

        app = launchApp(resetState: false, widgetGallery: true)
        for tile in [AccessibilityID.Screenshot.widgetMedium, AccessibilityID.Screenshot.widgetSmall,
                     AccessibilityID.Screenshot.lockCard, AccessibilityID.Screenshot.widgetLarge] {
            XCTAssertTrue(app.otherElements[tile].waitForExistence(timeout: 10))
        }
        capture(app, "emoji-widgets")
    }

    @MainActor
    func testEditAndCancelKeepTheSelectedIcon() {
        let app = launchApp()
        newHabit(in: app)
        let symbol = app.buttons[Form.symbol("figure.run")].firstMatch
        symbol.tap()
        XCTAssertTrue(symbol.isSelected)
        let field = chooseEmoji(in: app)
        pasteEmoji(into: field, in: app)
        chooseSymbols(in: app)
        XCTAssertEqual(chooseEmoji(in: app).value as? String, emoji)
        chooseSymbols(in: app)
        XCTAssertTrue(symbol.isSelected)
        let save = app.buttons[Form.saveButton]
        save.tap()
        waitForTodayRows(in: app)
        todayRows(in: app).firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.5)).tap()
        let edit = app.buttons[AccessibilityID.HabitDetail.editButton].firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 10))
        edit.tap()
        XCTAssertTrue(symbol.waitForExistence(timeout: 10))
        XCTAssertTrue(symbol.isSelected)
        pasteEmoji(into: chooseEmoji(in: app), in: app)
        save.tap()
        let icon = app.staticTexts[AccessibilityID.HabitDetail.icon]
        XCTAssertTrue(icon.waitForExistence(timeout: 10))
        XCTAssertEqual(icon.label, emoji)

        edit.tap()
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        XCTAssertEqual(field.value as? String, emoji)
        chooseSymbols(in: app)
        XCTAssertFalse(save.isEnabled)
        symbol.tap()
        app.buttons[Form.cancelButton].tap()
        XCTAssertTrue(icon.waitForExistence(timeout: 10))
        XCTAssertEqual(icon.label, emoji)
        edit.tap()
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        chooseSymbols(in: app)
        XCTAssertFalse(save.isEnabled)
        symbol.tap()
        save.tap()
        XCTAssertTrue(app.images[AccessibilityID.HabitDetail.icon].waitForExistence(timeout: 10))
    }

    @MainActor
    func testCancellingNewHabitInFrenchDiscardsTheDraft() {
        let app = launchApp(language: "fr")
        newHabit(in: app)
        let field = chooseEmoji(in: app)
        field.tap()
        field.typeText("abc")
        XCTAssertFalse(app.buttons[Form.saveButton].isEnabled)
        XCTAssertFalse(app.buttons[Form.clearEmoji].label.isEmpty)
        let error = app.staticTexts[Form.emojiError]
        XCTAssertTrue(error.waitForExistence(timeout: 5))
        XCTAssertEqual(error.label, "Utilise un seul emoji.")
        let keyboard = app.keyboards.firstMatch
        if keyboard.exists {
            XCTAssertLessThanOrEqual(error.frame.maxY, keyboard.frame.minY)
        }
        capture(app, "emoji-invalid-fr")
        app.buttons[Form.cancelButton].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 10))
        XCTAssertFalse(todayRows(in: app).firstMatch.exists)
    }

    @MainActor
    private func newHabit(in app: XCUIApplication) {
        let add = app.buttons[AccessibilityID.Today.newHabitButton].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        let name = app.textFields[Form.nameField]
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        name.tap()
        name.typeText("Study")
    }

    @MainActor
    private func chooseEmoji(in app: XCUIApplication) -> XCUIElement {
        app.segmentedControls[Form.iconKind].buttons.element(boundBy: 1).tap()
        let field = app.textFields[Form.emojiField]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        return field
    }

    @MainActor
    private func chooseSymbols(in app: XCUIApplication) {
        app.segmentedControls[Form.iconKind].buttons.element(boundBy: 0).tap()
    }

    /// The simulator keyboard cannot type every joined sequence. Paste
    /// through the system menu, exercising the real text field instead.
    @MainActor
    private func pasteEmoji(into field: XCUIElement, in app: XCUIApplication) {
        UIPasteboard.general.string = emoji
        field.press(forDuration: 1)
        let paste = app.menuItems["Paste"].firstMatch
        XCTAssertTrue(paste.waitForExistence(timeout: 5))
        paste.tap()
        XCTAssertEqual(field.value as? String, emoji)
    }
}
