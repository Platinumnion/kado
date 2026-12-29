import Foundation
import KadoCore

/// The habit detail calendar's display only. In particular, its
/// counter-target option does not change streaks, scores, schedules,
/// existing records, or any of the other views of those records.
nonisolated enum CounterCalendarDefaults {
    static let key = "kado.counterCalendar.requiresTarget"
    static let defaultValue = false
}

nonisolated enum MonthlyCalendarDayState: Equatable {
    case future
    case completed
    case partial
    case missed
    case paused
    case nonDue
    case beforeStart

    static func resolve(
        habit: Habit,
        completions: [Completion],
        day: Date,
        today: Date,
        calendar: Calendar,
        frequencyEvaluator: any FrequencyEvaluating,
        requiresCounterTarget: Bool
    ) -> Self {
        // Preserve the calendar's existing lifecycle precedence.
        // `today` is the logical day's midnight.
        if habit.isPaused(on: day, calendar: calendar) { return .paused }
        if day > today { return .future }
        if habit.isBeforeStart(day, completions: completions, calendar: calendar) {
            return .beforeStart
        }

        let positiveOnDay = completions.lazy.filter {
            $0.habitID == habit.id && $0.value > 0
                && calendar.isDate($0.date, inSameDayAs: day)
        }

        switch habit.type {
        case .negative:
            return positiveOnDay.isEmpty ? .completed : .missed
        case .binary, .counter, .timer:
            if !positiveOnDay.isEmpty {
                // Use the current configured target for historical days.
                // Sum positive records, as the Overview's DailyValue does.
                // Leave an invalid imported target on the legacy display
                // instead of making it impossible to complete a day.
                if requiresCounterTarget,
                   case .counter(let target) = habit.type,
                   target.isFinite, target > 0,
                   positiveOnDay.reduce(0.0, { $0 + $1.value }) < target {
                    return .partial
                }
                return .completed
            }
            // The common evaluator owns scheduled rest days and
            // archive handling (issue #57); don't duplicate its rules.
            return frequencyEvaluator.isDue(habit: habit, on: day, completions: completions)
                ? .missed : .nonDue
        }
    }
}
