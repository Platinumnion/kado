import Foundation

/// What the compact, unconfigured Today tile can show. It never uses
/// a selected-habit list: the snapshot's Today rows and day progress
/// describe the same scheduled-or-logged set as the main app.
public struct CompactTodayProgress: Sendable {
    /// Four columns, two rows. If there are more habits, one slot is
    /// reserved for an honest "+N" rather than silently dropping them.
    public static let columns = 4
    public static let capacity = 8

    public let rows: [WidgetTodayRow]
    public let overflowCount: Int
    public let progress: DayProgress

    public init(snapshot: WidgetSnapshot) {
        let allRows = snapshot.today
        let visibleCount = allRows.count > Self.capacity ? Self.capacity - 1 : Self.capacity
        self.rows = Array(allRows.prefix(visibleCount))
        self.overflowCount = allRows.count - rows.count
        self.progress = snapshot.dayProgress
    }

    /// The small tile's glyph describes success, not whether something
    /// was recorded. A negative habit's record is a slip; a clean day
    /// counts as done in both the whole-day total and its glyph.
    public enum Status: Equatable, Sendable {
        case done
        case partial
        case open

        public init(row: WidgetTodayRow) {
            if row.isDone {
                self = .done
            } else if row.habit.typeKind != .negative && row.status == .partial {
                self = .partial
            } else {
                self = .open
            }
        }
    }
}
