import Foundation
import SwiftData
import UserNotifications
import KadoCore

/// Owns the `UNUserNotificationCenterDelegate` and routes banner
/// actions (`Complete` / `Skip`) in-process, without the relaunch
/// that an `AppIntent`-backed action would force.
///
/// Wiring:
/// - `KadoApp` constructs one per launch, registers the
///   `kado.habit` category with its actions, and sets the
///   delegate on `UNUserNotificationCenter.current()`.
/// - When the user taps **Complete**, the manager reaches the live
///   SwiftData container via `ActiveContainer.shared.get()` — the
///   same path `CompleteHabitIntent` uses — and completes today via
///   `CompletionToggler`.
/// - After any mutation, it rebuilds the widget snapshot and asks
///   the scheduler to `rescheduleAll` so the now-completed day's
///   remaining requests go away.
///
/// Pure routing lives in `Self.route(actionIdentifier:userInfo:)`
/// so it's unit-testable without having to fabricate a real
/// `UNNotificationResponse` (which has no public init).
@MainActor
final class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    static let completeActionIdentifier = "kado.action.complete"
    static let skipActionIdentifier = "kado.action.skip"

    let scheduler: any NotificationScheduling
    let calendar: Calendar

    init(
        scheduler: any NotificationScheduling,
        calendar: Calendar = .current
    ) {
        self.scheduler = scheduler
        self.calendar = calendar
        super.init()
    }

    /// Installs the delegate and registers the `kado.habit` category.
    /// Idempotent — calling twice in the same process is safe.
    func configure() async {
        let center = UNUserNotificationCenter.current()
        center.delegate = self

        let complete = UNNotificationAction(
            identifier: Self.completeActionIdentifier,
            title: String(localized: "Complete"),
            options: [.authenticationRequired]
        )
        let skip = UNNotificationAction(
            identifier: Self.skipActionIdentifier,
            title: String(localized: "Skip"),
            options: []
        )
        let category = UNNotificationCategory(
            identifier: DefaultNotificationScheduler.categoryIdentifier,
            actions: [complete, skip],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([category])
    }

    // MARK: - Routing

    enum Decision: Equatable {
        case complete(UUID)
        case skip
        case openApp
        case unknown
    }

    /// Pure function extracting what the delegate should do from the
    /// action identifier + payload. No I/O, no SwiftData — cheap to
    /// test exhaustively. `nonisolated` because the delegate
    /// callback resolves routing before hopping to MainActor so the
    /// non-Sendable `userInfo` dictionary doesn't cross the Task
    /// boundary.
    nonisolated static func route(
        actionIdentifier: String,
        userInfo: [AnyHashable: Any]
    ) -> Decision {
        let idString = userInfo["habitID"] as? String ?? ""
        let habitID = UUID(uuidString: idString)

        switch actionIdentifier {
        case completeActionIdentifier:
            return habitID.map(Decision.complete) ?? .unknown
        case skipActionIdentifier:
            return .skip
        case UNNotificationDefaultActionIdentifier:
            return .openApp
        case UNNotificationDismissActionIdentifier:
            return .skip
        default:
            return .unknown
        }
    }

    // MARK: - UNUserNotificationCenterDelegate

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping @Sendable (UNNotificationPresentationOptions) -> Void
    ) {
        // iOS handles local reminders itself when the app is suspended.
        // While foregrounded, recheck a potentially stale request against
        // the live store before showing the banner.
        guard notification.request.identifier.hasPrefix(DefaultNotificationScheduler.identifierPrefix),
              let habitID = (notification.request.content.userInfo["habitID"] as? String)
                .flatMap(UUID.init(uuidString:))
        else {
            completionHandler([.banner, .sound])
            return
        }
        let scheduledComponents = (notification.request.trigger as? UNCalendarNotificationTrigger)?.dateComponents
        let deliveredAt = notification.date
        Task { @MainActor in
            let calendar = WeekStartDefaults.calendar()
            let fireDate = scheduledComponents.flatMap { calendar.date(from: $0) } ?? deliveredAt
            let shouldPresent = self.shouldPresentReminder(
                habitID: habitID, fireDate: fireDate, calendar: calendar
            )
            completionHandler(shouldPresent ? [.banner, .sound] : [])
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping @Sendable () -> Void
    ) {
        // Resolve routing synchronously in the nonisolated context
        // so only Sendable values (the enum case) cross into the
        // MainActor Task. `userInfo` is `[AnyHashable: Any]` — not
        // Sendable — so it must not be captured by the Task.
        let decision = Self.route(
            actionIdentifier: response.actionIdentifier,
            userInfo: response.notification.request.content.userInfo
        )

        Task { @MainActor in
            switch decision {
            case .complete(let habitID):
                await self.handleComplete(habitID: habitID)
            case .skip, .openApp, .unknown:
                break
            }
            completionHandler()
        }
    }

    private func shouldPresentReminder(habitID: UUID, fireDate: Date, calendar: Calendar) -> Bool {
        // A fetch failure is not proof of completion; keep the banner.
        guard let container = try? ActiveContainer.shared.get(),
              let records = try? container.mainContext.fetch(FetchDescriptor<HabitRecord>())
        else { return true }
        guard let record = records.first(where: { $0.id == habitID }) else { return false }
        let habit = record.snapshot
        let completions = record.completions?.compactMap(\.snapshot) ?? []
        return DefaultFrequencyEvaluator(calendar: calendar).isOutstanding(
            habit: habit, on: fireDate, completions: completions
        ) && ReminderOccurrencePolicy.needsAttention(
            habit: habit, completions: completions,
            fireDate: fireDate, boundary: DayStartDefaults.boundary(calendar: calendar)
        )
    }

    // MARK: - Complete handling

    private func handleComplete(habitID: UUID) async {
        guard let container = try? ActiveContainer.shared.get() else { return }
        let context = container.mainContext
        guard let record = fetchHabit(id: habitID, in: context) else { return }
        guard record.archivedAt == nil else { return }
        // Reuse the intent's pure core so binary/negative vs
        // counter/timer semantics stay in lockstep. Counter/timer
        // habits need numeric input, which the banner can't supply — the
        // user still gets to tap the banner to open the app.
        // The reminder fires on wall-clock time, but the tick it
        // applies lands on the logical day — so a 1am banner completes
        // the day Today is still showing. A stale/repeated Complete
        // action must not undo today's completion.
        _ = try? CompleteHabitIntent.apply(
            habitID: habitID,
            in: context,
            calendar: calendar,
            now: DayStartDefaults.boundary(calendar: calendar).loggingInstant(for: .now)
        )
        // Widgets and reminders both resync via WidgetReloader —
        // the "after habit mutation" postamble is already centralized.
        WidgetReloader.reloadAll(using: context)
    }

    private func fetchHabit(id: UUID, in context: ModelContext) -> HabitRecord? {
        let descriptor = FetchDescriptor<HabitRecord>()
        return (try? context.fetch(descriptor))?.first(where: { $0.id == id })
    }
}
