import XCTest

/// Pins the app's rendered language using the existing launch harness.
final class SimplifiedChineseTests: KadoUITestCase {
    @MainActor
    func testMainScreensAndHabitFormUseSimplifiedChinese() {
        let app = launchApp(
            language: "zh-Hans",
            locale: "zh_CN",
            suppressNameAutoFocus: true
        )
        tapTab(.today, in: app)
        let newHabit = app.buttons[AccessibilityID.Today.newHabitButton].firstMatch
        XCTAssertTrue(newHabit.waitForExistence(timeout: 10))
        XCTAssertEqual(newHabit.label, "新建习惯")
        capture(app, "zh-hans-today")
        newHabit.tap()

        let nameField = app.textFields[AccessibilityID.NewHabit.nameField].firstMatch
        XCTAssertTrue(nameField.waitForExistence(timeout: 10))
        XCTAssertEqual(nameField.placeholderValue, "习惯名称")
        let cancel = app.buttons[AccessibilityID.NewHabit.cancelButton].firstMatch
        let save = app.buttons[AccessibilityID.NewHabit.saveButton].firstMatch
        XCTAssertEqual(cancel.label, "取消")
        XCTAssertEqual(save.label, "保存")
        capture(app, "zh-hans-new-habit")
        cancel.tap()

        tapTab(.overview, in: app)
        XCTAssertTrue(app.buttons["创建第一个习惯"].firstMatch.waitForExistence(timeout: 10))
        capture(app, "zh-hans-overview")
        tapTab(.settings, in: app)
        let appearance = app.descendants(matching: .any)[AccessibilityID.Settings.appearanceRow].firstMatch
        scrollTo(appearance, in: app)
        XCTAssertTrue(appearance.label.contains("外观"))
        capture(app, "zh-hans-settings")
    }
}
