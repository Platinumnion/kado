import Foundation

/// Uncapped recorded counter amounts for one calendar month. Unlike
/// DailyValue, the amount is not a fraction of a target. A missing day
/// is absent, not a synthetic zero or an assessment of success.
public struct CounterHistorySeries {
    public struct Point: Identifiable {
        public let date: Date
        public let dayOfMonth: Int
        public let value: Double
        public var id: Date { date }
    }

    public let dayCount: Int
    public let points: [Point]
    public var total: Double { points.reduce(0) { $0 + $1.value } }

    /// The caller passes the same logical today and calendar as the
    /// detail calendar. Stored completion dates are already normalized
    /// for the logging day; do not apply the day rollover a second time.
    public init(
        habitID: UUID,
        completions: [Completion],
        month: Date,
        today: Date,
        calendar: Calendar
    ) {
        guard let interval = calendar.dateInterval(of: .month, for: month),
              let days = calendar.range(of: .day, in: .month, for: month) else {
            dayCount = 0
            points = []
            return
        }
        dayCount = days.count
        let lastDay = calendar.startOfDay(for: today)
        var totalsByDay: [Date: Double] = [:]
        for completion in completions where
            completion.habitID == habitID && completion.value.isFinite && completion.value > 0 {
            let day = calendar.startOfDay(for: completion.date)
            guard day >= interval.start, day < interval.end, day <= lastDay else { continue }
            totalsByDay[day, default: 0] += completion.value
        }
        points = totalsByDay.keys.sorted().compactMap { day in
            guard let value = totalsByDay[day], value.isFinite else { return nil }
            return Point(date: day, dayOfMonth: calendar.component(.day, from: day), value: value)
        }
    }
}
