import XCTest

/// Run on both iPhone and iPad, in light and dark appearances. The
/// attached images permit visual review of neutral chrome and the same
/// habit hues; picker selection alone cannot prove pixel colours.
final class AppAppearanceTests: KadoUITestCase {
    @MainActor
    func testSwitchChromeLiveAndPersistWithoutChangingHabitTheme() {
        // The focused Intel CI run hit the default 180-second watchdog.
        executionTimeAllowance = 360
        let app = launchApp(seedProduction: true, seedForScreenshots: true)
        waitForTodayRows(in: app)
        capture(app, "chrome-kado-today")
        openAppearance(in: app)

        let kado = row("kado", in: app)
        let system = row("system", in: app)
        XCTAssertTrue(kado.waitForExistence(timeout: 10))
        XCTAssertTrue(kado.isSelected)
        system.tap()
        let systemSelected = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: system)
        wait(for: [systemSelected], timeout: 5)
        XCTAssertFalse(kado.isSelected)
        capture(app, "chrome-system-settings")
        let habitTheme = app.descendants(matching: .any)[AccessibilityID.Settings.habitThemeRow("kado")].firstMatch
        scrollTo(habitTheme, in: app)
        XCTAssertTrue(habitTheme.isSelected, "The chrome choice must not change habit colours.")

        tapTab(.overview, in: app)
        capture(app, "chrome-system-overview")
        tapTab(.today, in: app)
        waitForTodayRows(in: app)
        capture(app, "chrome-system-today")

        app.terminate()
        app.launchArguments.removeAll { $0 == "-uiTestResetState" }
        app.launch()
        openAppearance(in: app)
        XCTAssertTrue(system.waitForExistence(timeout: 10))
        XCTAssertTrue(system.isSelected, "Chrome preference should survive relaunch.")
        kado.tap()
        let kadoSelected = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: kado)
        wait(for: [kadoSelected], timeout: 5)
        tapTab(.today, in: app)
        waitForTodayRows(in: app)
        capture(app, "chrome-restored-kado-today")
    }

    @MainActor
    func testSystemChromeWidgetGallery() {
        let gallery = launchApp(seedProduction: true, seedForScreenshots: true, widgetGallery: true, appAppearance: "system")
        for identifier in [AccessibilityID.Screenshot.widgetSmall, AccessibilityID.Screenshot.widgetMedium, AccessibilityID.Screenshot.widgetLarge] {
            let tile = gallery.otherElements[identifier]
            XCTAssertTrue(tile.waitForExistence(timeout: 30))
            let attachment = XCTAttachment(screenshot: tile.screenshot())
            attachment.name = "system-\(identifier)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }

    @MainActor
    private func openAppearance(in app: XCUIApplication) {
        tapTab(.settings, in: app)
        let link = app.descendants(matching: .any)[AccessibilityID.Settings.appearanceRow].firstMatch
        if row("system", in: app).exists { return }
        scrollTo(link, in: app)
        link.tap()
    }

    private func row(_ value: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[AccessibilityID.Settings.appAppearanceRow(value)].firstMatch
    }
}
