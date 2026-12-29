import Foundation

/// Whether a scheduled occurrence still needs the user's attention.
/// The schedule itself keeps its existing wall-clock cadence; the
/// completion check belongs to the logical day at the alarm's time.
nonisolated public enum ReminderOccurrencePolicy {
    public static func needsAttention(
        habit: Habit,
        completions: [Completion],
        fireDate: Date,
        boundary: DayBoundary
    ) -> Bool {
        guard habit.remindersEnabled, habit.archivedAt == nil else { return false }
        let day = boundary.startOfDay(for: fireDate)
        guard !habit.isPaused(on: day, calendar: boundary.calendar) else { return false }

        // A "don't" habit remains an ongoing goal until the day ends.
        // An empty row is on track rather than a finished action, and
        // a positive record is a slip, not evidence to skip a reminder.
        if case .negative = habit.type { return true }

        let state = HabitRowState.resolve(
            habit: habit,
            completions: completions.filter { $0.habitID == habit.id },
            calendar: boundary.calendar,
            asOf: day
        )
        return !state.isDone(for: habit)
    }
}
