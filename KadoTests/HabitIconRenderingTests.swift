import SwiftUI
import Testing
@testable import Kado
import KadoCore

/// These views combine their accessibility children. Compare two renders
/// that differ only by icon, so the test catches a blank Image(systemName:)
/// without pinning a specific OS version's emoji artwork.
@MainActor
struct HabitIconRenderingTests {
    @Test("The archive and widget views draw the chosen emoji")
    func renderedIcons() throws {
        let first = try render("👩🏽‍💻")
        let second = try render("🌱")
        for (surface, image) in first {
            #expect(image != second[surface], "\(surface) should change with the icon")
        }
    }

    private func render(_ icon: String) throws -> [String: Data] {
        let date = TestCalendar.day(0)
        let record = HabitRecord(name: "Read", createdAt: date, archivedAt: date, icon: icon)
        let habit = WidgetHabit(
            id: record.id, name: record.name, color: .blue, icon: icon, typeKind: .counter, target: 2
        )
        var row = WidgetTodayRow(
            habit: habit, status: .none, progress: 0, valueToday: nil, streak: 0, scorePercent: 0
        )
        let snapshot = WidgetSnapshot(
            generatedAt: date, habits: [habit], today: [row], totalDueToday: 1, completedToday: 0,
            matrix: [WidgetMatrixRow(habit: habit, cells: [])], matrixDays: []
        )
        let home = SelectedSnapshotEntry(date: date, snapshot: snapshot, habitIDs: [])
        let lock = PickedSnapshotEntry(date: date, snapshot: snapshot, habitID: habit.id)
        let archived = ArchivedHabitRowView(row: ArchivedHabitRow(record), archivedOn: "Today")
        row.isDueToday = false
        return try [
            "archive": pixels(archived, 320, 80),
            "small": pixels(TodayGridSmallView(entry: home), 150, 150),
            "medium": pixels(TodayProgressMediumView(entry: home), 330, 150),
            "weekly": pixels(WeeklyGridLargeView(entry: home), 330, 330),
            "not due": pixels(HabitWidgetCell(row: row), 150, 48),
            "circular": pixels(LockCircularView(entry: lock), 76, 76),
            "rectangular": pixels(LockRectangularView(entry: lock), 172, 76)
        ]
    }

    private func pixels(_ view: some View, _ width: CGFloat, _ height: CGFloat) throws -> Data {
        let renderer = ImageRenderer(content: view.frame(width: width, height: height))
        return try #require(renderer.uiImage?.pngData())
    }
}
