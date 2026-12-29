import Foundation
import Testing
import KadoCore

@Suite("Compact Today widget")
struct CompactTodayProgressTests {
    private func row(
        _ name: String,
        type: WidgetHabitTypeKind = .binary,
        status: WidgetStatus = .none,
        progress: Double = 0
    ) -> WidgetTodayRow {
        WidgetTodayRow(
            habit: WidgetHabit(
                id: UUID(), name: name, color: .green, icon: "leaf.fill",
                typeKind: type, target: nil
            ),
            status: status,
            progress: progress,
            valueToday: nil,
            streak: 0,
            scorePercent: 0
        )
    }

    private func snapshot(
        _ today: [WidgetTodayRow], extraHabits: [WidgetHabit] = []
    ) -> WidgetSnapshot {
        WidgetSnapshot(
            generatedAt: .now,
            habits: today.map(\.habit) + extraHabits,
            today: today,
            totalDueToday: today.count,
            completedToday: today.filter(\.isDone).count,
            matrix: [],
            matrixDays: []
        )
    }

    @Test("Shows today's actual rows in order and excludes other active habits")
    func dueSet() {
        let today = [row("Daily", status: .complete), row("Logged off-schedule")]
        let tomorrow = row("Tomorrow").habit
        let model = CompactTodayProgress(snapshot: snapshot(today, extraHabits: [tomorrow]))
        #expect(model.rows.map(\.id) == today.map(\.id))
        #expect(model.overflowCount == 0)
        #expect(model.progress == DayProgress(completed: 1, total: 2))
    }

    @Test("All eight slots show habits when they fit")
    func capacity() {
        let today = (1...8).map { row("Habit \($0)") }
        let model = CompactTodayProgress(snapshot: snapshot(today))
        #expect(CompactTodayProgress.columns == 4)
        #expect(CompactTodayProgress.capacity == 8)
        #expect(model.rows.map(\.id) == today.map(\.id))
        #expect(model.overflowCount == 0)
    }

    @Test("Overflow reserves one slot and total includes every hidden habit")
    func overflow() {
        for count in [9, 12, 100] {
            let today = (1...count).map { row("Habit \($0)", status: $0 > 7 ? .complete : .none) }
            let model = CompactTodayProgress(snapshot: snapshot(today))
            #expect(model.rows.map(\.id) == today.prefix(7).map(\.id))
            #expect(model.overflowCount == count - 7)
            #expect(model.rows.count + 1 == CompactTodayProgress.capacity)
            #expect(model.progress == DayProgress(completed: count - 7, total: count))
        }
    }

    @Test("Empty day does not claim that all habits are complete")
    func empty() {
        let model = CompactTodayProgress(snapshot: .empty)
        #expect(model.rows.isEmpty)
        #expect(model.overflowCount == 0)
        #expect(model.progress == .empty)
        #expect(!model.progress.isComplete)
    }

    @Test("Glyph status matches success, including negative habits and partial targets")
    func status() {
        typealias Status = CompactTodayProgress.Status
        let cases: [(WidgetTodayRow, Status)] = [
            (row("Open"), .open),
            (row("Complete", status: .complete), .done),
            (row("Counter", type: .counter, status: .partial, progress: 0.5), .partial),
            (row("Timer", type: .timer, status: .partial, progress: 0.5), .partial),
            (row("Counter target", type: .counter, status: .complete, progress: 1), .done),
            (row("Timer target", type: .timer, status: .complete, progress: 1), .done),
            (row("Clean day", type: .negative), .done),
            (row("Slip", type: .negative, status: .complete), .open),
        ]
        for (row, expected) in cases {
            #expect(Status(row: row) == expected)
            #expect((expected == .done) == row.isDone)
        }
        let model = CompactTodayProgress(snapshot: snapshot(cases.map(\.0)))
        #expect(model.progress.completed == 4)
        #expect(model.progress.total == 8)
    }
}
