import Foundation
import WidgetKit

/// Entry for the home widgets, which show several user-picked habits.
/// `habitIDs` is the pick, in pick order; empty means the user hasn't
/// chosen, which shows everything — the state every freshly added
/// widget starts in, and the one an already-placed widget inherits
/// when a build swaps `StaticConfiguration` for `AppIntentConfiguration`
/// under it.
public struct SelectedSnapshotEntry: TimelineEntry, Sendable {
    public let date: Date
    public let snapshot: WidgetSnapshot
    public let habitIDs: [UUID]
    public let outstandingOnly: Bool

    public init(date: Date, snapshot: WidgetSnapshot, habitIDs: [UUID], outstandingOnly: Bool = false) {
        self.date = date
        self.snapshot = snapshot
        self.habitIDs = habitIDs
        self.outstandingOnly = outstandingOnly
    }

    /// The today rows this widget should draw, given its family's
    /// capacity.
    public func todayRows(limit: Int) -> [WidgetTodayRow] {
        WidgetHabitSelection.todayRows(
            from: snapshot, selecting: habitIDs, limit: limit, outstandingOnly: outstandingOnly
        )
    }

    /// The weekly-matrix rows this widget should draw.
    public func matrixRows(limit: Int) -> [WidgetMatrixRow] {
        WidgetHabitSelection.matrixRows(from: snapshot, selecting: habitIDs, limit: limit)
    }

    /// The "N / M done" summary for the medium widget.
    public func progress(limit: Int) -> (completed: Int, total: Int) {
        WidgetHabitSelection.progress(
            from: snapshot, selecting: habitIDs, limit: limit, outstandingOnly: outstandingOnly
        )
    }

    /// An empty pick is not necessarily a finished day. In the
    /// default mode a known, not-due pick still renders dimmed; in
    /// outstanding mode it is excluded. A fully completed due pick,
    /// however, must not be mistaken for a stale or unscheduled pick.
    public func isFilteredOut(limit: Int) -> Bool {
        guard !habitIDs.isEmpty else { return false }
        if outstandingOnly { return progress(limit: limit).total == 0 }
        return todayRows(limit: limit).isEmpty
    }

    /// The empty-state copy for an intentionally filtered tile whose
    /// entire due pick is complete. Other, unpicked habits may remain.
    public func allPickedHabitsDone(limit: Int) -> Bool {
        guard outstandingOnly, !habitIDs.isEmpty else { return false }
        let count = progress(limit: limit)
        return count.total > 0 && count.completed == count.total
    }

    /// `true` when there is a pick and nothing in it is due today, so
    /// the medium tile has no summary worth printing over its dimmed
    /// rows.
    public func hasNothingDue(limit: Int) -> Bool {
        !habitIDs.isEmpty && progress(limit: limit).total == 0
    }
}
