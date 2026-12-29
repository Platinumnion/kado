import Foundation
import UserNotifications

/// Production `NotificationScheduling` implementation. Composes a
/// `UserNotificationCenterProtocol` with the domain's frequency
/// evaluator and streak calculator to derive the next 7 days of due
/// reminders.
///
/// `nonisolated` so the service can be constructed off-MainActor.
/// Each method is `async` and the underlying center does its own
/// locking, so no actor isolation is required here.
public final class DefaultNotificationScheduler: NotificationScheduling, @unchecked Sendable {
    /// Identifier prefix for all pending requests we own. Lets us
    /// filter-and-remove without touching unrelated notifications
    /// the app might register for in the future.
    public static let identifierPrefix = "kado.reminder."

    /// Category identifier for the habit-reminder actions. The
    /// `NotificationManager` in the main app registers matching
    /// `UNNotificationCategory` actions under this ID.
    public static let categoryIdentifier = "kado.habit"

    /// Existing seven-civil-day rolling window. iOS limits pending
    /// requests; the app's active transition tops the window up.
    public static let windowDays = 7

    let center: any UserNotificationCenterProtocol
    let frequencyEvaluator: (any FrequencyEvaluating)?
    let streakCalculator: (any StreakCalculating)?
    let calendarProvider: @Sendable () -> Calendar
    let now: @Sendable () -> Date
    let dayStartHour: @Sendable () -> Int

    /// Resolve the calendar, day start and default services together
    /// on every reconciliation. Production provides live preferences
    /// (including the current time zone); tests can pin a calendar and
    /// inject their own services without touching shared defaults.
    public init(
        center: any UserNotificationCenterProtocol,
        frequencyEvaluator: (any FrequencyEvaluating)? = nil,
        streakCalculator: (any StreakCalculating)? = nil,
        calendar: Calendar = .current,
        now: @escaping @Sendable () -> Date = { Date() },
        calendarProvider: (@Sendable () -> Calendar)? = nil,
        dayStartHour: @escaping @Sendable () -> Int = { 0 }
    ) {
        self.center = center
        self.frequencyEvaluator = frequencyEvaluator
        self.streakCalculator = streakCalculator
        self.calendarProvider = calendarProvider ?? { calendar }
        self.now = now
        self.dayStartHour = dayStartHour
    }

    public func rescheduleAll(habits: [Habit], completions: [Completion]) async {
        let calendar = calendarProvider()
        let boundary = DayBoundary(calendar: calendar, startHour: dayStartHour())
        let frequencyEvaluator = self.frequencyEvaluator ?? DefaultFrequencyEvaluator(calendar: calendar)
        let streakCalculator = self.streakCalculator ?? DefaultStreakCalculator(calendar: calendar)
        let reference = now()
        let today = calendar.startOfDay(for: reference)
        var desired: [(request: UNNotificationRequest, fireDate: Date)] = []

        for habit in habits where habit.remindersEnabled && habit.archivedAt == nil {
            let habitCompletions = completions.filter { $0.habitID == habit.id }
            let streak = streakCalculator.current(for: habit, completions: habitCompletions, asOf: reference)
            for offset in 0..<Self.windowDays {
                guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
                // Keep the existing civil-day frequency cadence and
                // weekly-quota rule. Completion is a separate check at
                // the alarm's wall-clock time, which can belong to the
                // previous logical day under a custom rollover.
                guard frequencyEvaluator.isOutstanding(
                    habit: habit, on: day, completions: habitCompletions
                ) else { continue }
                var components = calendar.dateComponents([.year, .month, .day], from: day)
                components.hour = habit.reminderHour
                components.minute = habit.reminderMinute
                components.timeZone = calendar.timeZone
                // Never re-register a past occurrence: undoing today's
                // completion after the alarm time must not replay it.
                guard let fireDate = calendar.date(from: components),
                      fireDate > reference,
                      ReminderOccurrencePolicy.needsAttention(
                        habit: habit, completions: habitCompletions,
                        fireDate: fireDate, boundary: boundary
                      )
                else { continue }
                desired.append((makeRequest(habit: habit, day: day, streak: streak,
                                            components: components, calendar: calendar), fireDate))
            }
        }

        // Only remove obsolete occurrences. Adding a request with an
        // existing identifier replaces that request in UserNotifications;
        // it does not first leave tomorrow's reminder unscheduled.
        let pending = await center.pendingNotificationRequests()
        let desiredIDs = Set(desired.map { $0.request.identifier })
        let obsolete = pending.map(\.identifier).filter {
            $0.hasPrefix(Self.identifierPrefix) && !desiredIDs.contains($0)
        }
        if !obsolete.isEmpty {
            await center.removePendingNotificationRequests(withIdentifiers: obsolete)
        }
        for occurrence in desired {
            // Reading pending requests and removing obsolete ones may
            // have crossed the fire time. Recheck the exact civil
            // timestamp just before registration so wake/reconciliation
            // cannot re-add an occurrence that has just elapsed.
            guard occurrence.fireDate > now() else { continue }
            try? await center.add(occurrence.request)
        }
    }

    public func cancel(habitID: UUID) async {
        let pending = await center.pendingNotificationRequests()
        let prefix = Self.identifierPrefix + habitID.uuidString + "."
        let matches = pending
            .map(\.identifier)
            .filter { $0.hasPrefix(prefix) }
        await center.removePendingNotificationRequests(withIdentifiers: matches)
    }

    public func requestAuthorizationIfNeeded() async -> UNAuthorizationStatus {
        let current = await center.authorizationStatus()
        guard current == .notDetermined else { return current }
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        return await center.authorizationStatus()
    }

    // MARK: - Internals

    private func makeRequest(
        habit: Habit,
        day: Date,
        streak: Int,
        components: DateComponents,
        calendar: Calendar
    ) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        // Title is the habit name — that's what the user asked to be
        // reminded of. Body (when present) augments with a streak
        // nudge. Keeping title + body non-redundant avoids iOS
        // stacking "Meditate" over "Meditate."
        content.title = habit.name
        if let bodyText = composeBody(streak: streak) {
            content.body = bodyText
        }
        content.categoryIdentifier = Self.categoryIdentifier
        content.userInfo = ["habitID": habit.id.uuidString]
        content.sound = .default

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)

        let identifier = Self.identifierPrefix + habit.id.uuidString + "." + dayFormatter(calendar: calendar).string(from: day)
        return UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
    }

    private func composeBody(streak: Int) -> String? {
        guard streak > 0 else { return nil }
        let format = String(
            localized: "notifications.body.streak",
            defaultValue: "%lld day streak — keep it going",
            comment: "Reminder banner body when a habit has an active streak. Argument: streak length in days."
        )
        return String(format: format, streak)
    }

    private func dayFormatter(calendar: Calendar) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = calendar.timeZone
        return f
    }
}
