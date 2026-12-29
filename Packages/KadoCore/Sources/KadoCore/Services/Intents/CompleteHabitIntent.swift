import AppIntents
import Foundation
import SwiftData

/// Completes today's binary or negative habit by default.
/// An explicit toggle option lets widget rows and shortcuts undo it.
/// Counter and timer habits need the app's per-type input UI, so
/// this intent refuses them and signals the system to surface
/// the habit in the app instead.
///
/// Runs in the main app process — `openAppWhenRun = true` so
/// tapping a widget `Button(intent:)` opens the app, which then
/// updates the completion against SwiftData. This trades silent
/// completion for the simpler single-container story the widget
/// snapshot architecture requires. Siri hears a spoken dialog via
/// `ProvidesDialog`; on iOS 18+ the app-open is backgrounded when
/// `perform()` doesn't present UI, so Siri feels snappy.
public struct CompleteHabitIntent: AppIntent {
    public static let title: LocalizedStringResource = "Complete Habit"
    public static let description = IntentDescription(
        "Mark a habit as done for today. Enable Toggle Completion to undo an existing completion."
    )

    /// Always opens the main app because the widget extension
    /// can't safely attach SwiftData — see `WidgetSnapshotBuilder`
    /// for the snapshot-based read path.
    public static let openAppWhenRun: Bool = true

    @Parameter(title: "Habit")
    public var habit: HabitEntity

    /// Shortcuts and Siri mark a habit done without undoing an existing
    /// completion. Widget row buttons opt in to the original toggle.
    @Parameter(title: "Toggle Completion", default: false)
    public var toggleCompletion: Bool

    public init() {}

    public init(habit: HabitEntity, toggleCompletion: Bool = false) {
        self.habit = habit
        self.toggleCompletion = toggleCompletion
    }

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        // Reuse the app's live container — opening a fresh one in
        // the same process would fight for CloudKit ownership and
        // trap. `openAppWhenRun = true` guarantees the app primes
        // `ActiveContainer.shared` before this method runs.
        let container = try ActiveContainer.shared.get()
        // Honour "Day starts at": completing at 1am should tick the
        // day the user is still in, matching what Today shows.
        let outcome = try Self.apply(
            habitID: habit.id,
            in: container.mainContext,
            calendar: .current,
            now: DayStartDefaults.boundary().loggingInstant(for: .now),
            toggleCompletion: toggleCompletion
        )
        // Refresh the widget snapshot only when something was written.
        if outcome == .toggledOn || outcome == .toggledOff {
            WidgetSnapshotBuilder.rebuildAndWrite(using: container.mainContext)
            await RemindersSync.rescheduleAll(using: container.mainContext)?.value
        }
        return .result(dialog: Self.dialog(for: outcome, habitName: habit.name))
    }

    /// Testable core of the intent. Fetches the habit, completes
    /// today's habit unless explicit toggle mode is enabled, and
    /// returns what happened so the caller can decide what to
    /// speak or whether to hop to the app.
    @MainActor
    public static func apply(
        habitID: UUID,
        in context: ModelContext,
        calendar: Calendar,
        now: Date,
        toggleCompletion: Bool = false
    ) throws -> Outcome {
        // Widget extension can't compile `#Predicate` — fetch all
        // and search in Swift. See WidgetSnapshotBuilder.build.
        let descriptor = FetchDescriptor<HabitRecord>()
        guard let record = try context.fetch(descriptor).first(where: { $0.id == habitID }) else {
            throw IntentError.habitNotFound
        }
        guard record.archivedAt == nil else {
            throw IntentError.habitArchived
        }
        switch record.type {
        case .binary, .negative:
            let toggler = CompletionToggler(calendar: calendar)
            if toggleCompletion {
                let result = toggler.toggleToday(for: record, on: now, in: context)
                try context.save()
                switch result {
                case .completed: return .toggledOn
                case .uncompleted: return .toggledOff
                }
            }

            // A repeat automation is a no-op, not an undo. Use the
            // same positive-value test as the app's completion logic:
            // a note-only (zero-value) record doesn't count as done.
            if record.completions?.contains(where: {
                $0.value > 0 && calendar.isDate($0.date, inSameDayAs: now)
            }) == true {
                return .alreadyCompleted
            }

            // Reuse a note-only record instead of inserting a duplicate.
            toggler.setValueToday(1, for: record, on: now, in: context)
            try context.save()
            return .toggledOn
        case .counter, .timer:
            return .opensApp
        }
    }

    /// Picks the spoken Siri dialog for a given outcome. Separated
    /// so tests can assert dialog content without booting an intent
    /// host.
    public static func dialog(for outcome: Outcome, habitName: String) -> IntentDialog {
        switch outcome {
        case .toggledOn:
            return IntentDialog("Marked \(habitName) as done.")
        case .toggledOff:
            return IntentDialog("Unmarked \(habitName).")
        case .alreadyCompleted:
            return IntentDialog("\(habitName) is already marked as done.")
        case .opensApp:
            return IntentDialog("\(habitName) needs a value — opening Kadō.")
        }
    }

    public enum Outcome: Equatable {
        case toggledOn
        case toggledOff
        case alreadyCompleted
        case opensApp
    }

    public enum IntentError: Error, LocalizedError {
        case habitNotFound
        case habitArchived

        public var errorDescription: String? {
            switch self {
            case .habitNotFound: "This habit no longer exists."
            case .habitArchived: "This habit is archived."
            }
        }
    }

}
