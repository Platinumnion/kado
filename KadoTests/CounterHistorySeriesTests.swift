import Foundation
import Testing
import KadoCore

@Suite("Counter history series")
@MainActor
struct CounterHistorySeriesTests {
    private let calendar = TestCalendar.utc
    private let habitID = UUID()

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0) -> Date {
        TestCalendar.instant(calendar, year, month, day, hour)
    }

    private func entry(_ date: Date, _ value: Double, habitID: UUID? = nil) -> Completion {
        Completion(habitID: habitID ?? self.habitID, date: date, value: value)
    }

    @Test("Daily bars are uncapped sums in date order, with only recorded positive days")
    func sumsRawCounts() {
        let series = CounterHistorySeries(
            habitID: habitID,
            completions: [
                entry(date(2026, 4, 9), 12),
                entry(date(2026, 4, 2, 20), 2.5),
                entry(date(2026, 4, 2, 9), 3),
                entry(date(2026, 4, 3), 0),
                entry(date(2026, 4, 4), -2),
                entry(date(2026, 4, 2), 99, habitID: UUID()),
                entry(date(2026, 4, 5), .infinity),
                entry(date(2026, 4, 6), .nan)
            ],
            month: date(2026, 4, 13),
            today: date(2026, 4, 13),
            calendar: calendar
        )
        #expect(series.dayCount == 30)
        #expect(series.points.map(\.dayOfMonth) == [2, 9])
        #expect(series.points.map(\.value) == [5.5, 12])
        #expect(series.points.map(\.date) == [date(2026, 4, 2), date(2026, 4, 9)])
        #expect(series.total == 17.5)
    }

    @Test("Month bounds are half-open and future logical days are omitted")
    func monthBounds() {
        let entries = [
            entry(date(2024, 1, 31, 23), 99),
            entry(date(2024, 2, 1), 2),
            entry(date(2024, 2, 29, 23), 7),
            entry(date(2024, 3, 1), 100)
        ]
        let pastMonth = CounterHistorySeries(
            habitID: habitID, completions: entries, month: date(2024, 2, 15),
            today: date(2024, 3, 2), calendar: calendar
        )
        #expect(pastMonth.dayCount == 29)
        #expect(pastMonth.points.map(\.dayOfMonth) == [1, 29])
        #expect(pastMonth.points.map(\.value) == [2, 7])

        let partialMonth = CounterHistorySeries(
            habitID: habitID, completions: entries, month: date(2024, 2, 15),
            today: date(2024, 2, 1), calendar: calendar
        )
        #expect(partialMonth.points.map(\.dayOfMonth) == [1])
    }

    @Test("An empty month has no synthetic bars")
    func emptyMonth() {
        let series = CounterHistorySeries(
            habitID: habitID, completions: [entry(date(2026, 3, 5), 4)],
            month: date(2026, 4, 1), today: date(2026, 4, 13), calendar: calendar
        )
        #expect(series.points.isEmpty)
        #expect(series.total == 0)
    }

    @Test("Grouping uses the injected calendar across midnight DST transitions")
    func daylightSaving() {
        let havana = TestCalendar.havana
        let observations = [
            entry(TestCalendar.instant(havana, 2026, 3, 7, 23), 4),
            entry(TestCalendar.instant(havana, 2026, 3, 8, 1), 2),
            entry(TestCalendar.instant(havana, 2026, 3, 8, 23), 3),
            entry(TestCalendar.instant(havana, 2026, 3, 9, 0), 8)
        ]
        let series = CounterHistorySeries(
            habitID: habitID, completions: observations,
            month: TestCalendar.instant(havana, 2026, 3, 1),
            today: TestCalendar.instant(havana, 2026, 3, 9),
            calendar: havana
        )
        #expect(series.points.map(\.dayOfMonth) == [7, 8, 9])
        #expect(series.points.map(\.value) == [4, 5, 8])
        #expect(series.points[1].date == havana.startOfDay(for: observations[1].date))
    }

    @Test("Rebuilding from edited snapshots reflects edits and deletion")
    func editedSnapshots() {
        let day = date(2026, 4, 2)
        var edited = entry(day, 2)
        let month = date(2026, 4, 13)
        func series(_ completions: [Completion]) -> CounterHistorySeries {
            CounterHistorySeries(
                habitID: habitID, completions: completions, month: month,
                today: month, calendar: calendar
            )
        }
        #expect(series([edited]).total == 2)
        edited.value = 11
        #expect(series([edited]).total == 11)
        #expect(series([]).points.isEmpty)
    }
}
