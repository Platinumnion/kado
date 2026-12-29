import Foundation
import SwiftData

/// Reconcile the local pending-request set from the current store.
/// View mutations and AppIntents use this same queue, so an older
/// snapshot cannot re-add a reminder after a newer completion removed it.
@MainActor
public enum RemindersSync {
    private static var pending: Task<Void, Never>?

    /// Queue the reconciliation in mutation order. Returning its task
    /// lets an AppIntent await cancellation before the system suspends
    /// the app. Views can keep using the nonblocking call.
    @discardableResult
    public static func rescheduleAll(using context: ModelContext) -> Task<Void, Never>? {
        guard let scheduler = ActiveScheduler.shared.get(),
              let habits = try? context.fetch(FetchDescriptor<HabitRecord>()),
              let completions = try? context.fetch(FetchDescriptor<CompletionRecord>())
        else { return nil }

        let habitSnapshots = habits.map(\.snapshot)
        let completionSnapshots = completions.compactMap(\.snapshot)
        let previous = pending
        let task = Task {
            await previous?.value
            await scheduler.rescheduleAll(
                habits: habitSnapshots,
                completions: completionSnapshots
            )
        }
        pending = task
        return task
    }
}
