import Foundation
import Testing
import UserNotifications
@testable import Kado
import KadoCore

@Suite("DefaultNotificationScheduler")
@MainActor
struct DefaultNotificationSchedulerTests {
    /// Convenience: build a scheduler + fake center anchored to
    /// `TestCalendar`'s Monday reference date so every test reasons
    /// about the same "today" before the default 9 AM reminder.
    private func makeScheduler(now: Date = TestCalendar.instant(TestCalendar.utc, 2026, 4, 13, 8))
        -> (DefaultNotificationScheduler, FakeUserNotificationCenter)
    {
        let center = FakeUserNotificationCenter()
        let scheduler = DefaultNotificationScheduler(
            center: center,
            frequencyEvaluator: DefaultFrequencyEvaluator(calendar: TestCalendar.utc),
            streakCalculator: DefaultStreakCalculator(calendar: TestCalendar.utc),
            calendar: TestCalendar.utc,
            now: { now }
        )
        return (scheduler, center)
    }

    private func makeHabit(
        frequency: Frequency = .daily,
        createdOffset: Int = -30,
        reminderHour: Int = 9,
        reminderMinute: Int = 0,
        remindersEnabled: Bool = true,
        archivedOffset: Int? = nil
    ) -> Habit {
        Habit(
            name: "Meditate",
            frequency: frequency,
            type: .binary,
            createdAt: TestCalendar.day(createdOffset),
            archivedAt: archivedOffset.map { TestCalendar.day($0) },
            remindersEnabled: remindersEnabled,
            reminderHour: reminderHour,
            reminderMinute: reminderMinute
        )
    }

    // MARK: - Opt-in gating

    @Test("Reminders off yields no pending requests")
    func remindersOff() async {
        let (scheduler, center) = makeScheduler()
        let habit = makeHabit(remindersEnabled: false)
        await scheduler.rescheduleAll(habits: [habit], completions: [])
        #expect(center.pending.isEmpty)
    }

    // MARK: - Frequency coverage

    @Test("Daily habit yields 7 requests spanning the next 7 days")
    func dailyWindow() async {
        let (scheduler, center) = makeScheduler()
        let habit = makeHabit(frequency: .daily)
        await scheduler.rescheduleAll(habits: [habit], completions: [])
        #expect(center.pending.count == 7)
    }

    @Test("specificDays(Mon/Wed/Fri) yields three requests in a typical week")
    func specificDaysWindow() async {
        let (scheduler, center) = makeScheduler()
        let days: Set<Weekday> = [.monday, .wednesday, .friday]
        let habit = makeHabit(frequency: .specificDays(days))
        await scheduler.rescheduleAll(habits: [habit], completions: [])
        #expect(center.pending.count == 3)
    }

    @Test("everyNDays(3) with no completions falls back to the createdAt grid")
    func everyNDaysWindow() async {
        let (scheduler, center) = makeScheduler()
        // createdAt at day(-6). In the 7-day window 0..6, due when
        // (dayOffset + 6) % 3 == 0 → days 0, 3, 6.
        let habit = makeHabit(frequency: .everyNDays(3), createdOffset: -6)
        await scheduler.rescheduleAll(habits: [habit], completions: [])
        #expect(center.pending.count == 3)
    }

    @Test("everyNDays reminders follow the last completion, not the createdAt grid")
    func everyNDaysWindowFollowsLastCompletion() async {
        let (scheduler, center) = makeScheduler()
        // Same habit, but done yesterday — a day off the createdAt
        // grid. The cycle re-anchors there, so the window 0...6 is due
        // on days 2 and 5, not 0, 3 and 6. Without a completion in the
        // fixture this path is never exercised: the anchor falls back
        // to createdAt and the test passes against the old rule.
        let habit = makeHabit(frequency: .everyNDays(3), createdOffset: -6)
        let completions = [Completion(habitID: habit.id, date: TestCalendar.day(-1))]
        await scheduler.rescheduleAll(habits: [habit], completions: completions)
        #expect(center.pending.count == 2)
    }

    @Test("daysPerWeek(3) stays silent while the sliding window holds three completions")
    func daysPerWeekSaturated() async {
        let (scheduler, center) = makeScheduler()
        let habit = makeHabit(frequency: .daysPerWeek(3))
        // Three completions all on today — every 7-day window
        // ending on a day in [d0, d6] contains today, so
        // countInWindow == 3 for each day evaluated and no
        // reminder fires in the window.
        let completions: [Completion] = (0..<3).map { _ in
            Completion(habitID: habit.id, date: TestCalendar.day(0))
        }
        await scheduler.rescheduleAll(habits: [habit], completions: completions)
        #expect(center.pending.isEmpty)
    }

    // MARK: - Past occurrences / lifecycle reconciliation

    @Test("Opening the app after the configured reminder schedules tomorrow, not the elapsed occurrence")
    func firstOpenAfterReminder() async throws {
        let calendar = TestCalendar.utc
        let now = TestCalendar.instant(calendar, 2026, 4, 13, 12)
        let (scheduler, center) = makeScheduler(now: now)
        let habit = makeHabit()

        // No completions: the habit is still outstanding, but this
        // does not turn its earlier reminder into a new one.
        await scheduler.rescheduleAll(habits: [habit], completions: [])
        #expect(center.pending.count == 6)
        #expect(!center.pending.contains { $0.identifier.hasSuffix("2026-04-13") })
        #expect(center.pending.first?.identifier.hasSuffix("2026-04-14") == true)
        for request in center.pending {
            let trigger = try #require(request.trigger as? UNCalendarNotificationTrigger)
            let fireDate = try #require(calendar.date(from: trigger.dateComponents))
            #expect(fireDate > now)
        }
    }

    @Test("Rebuilding after a delivery does not re-add that same habit/day, even repeatedly")
    func noElapsedReRegistration() async throws {
        let calendar = TestCalendar.utc
        let before = TestCalendar.instant(calendar, 2026, 4, 13, 8, 59, 59)
        let atReminder = TestCalendar.instant(calendar, 2026, 4, 13, 9)
        let after = TestCalendar.instant(calendar, 2026, 4, 13, 12)
        let (scheduler, center) = makeScheduler(now: before)
        let early = makeHabit()
        let late = makeHabit(reminderHour: 21)
        let todaySuffix = ".2026-04-13"
        let earlyID = DefaultNotificationScheduler.identifierPrefix + early.id.uuidString + todaySuffix
        let lateID = DefaultNotificationScheduler.identifierPrefix + late.id.uuidString + todaySuffix

        await scheduler.rescheduleAll(habits: [early, late], completions: [])
        #expect(center.pending.count == 14)
        #expect(center.addedIdentifiers.filter { $0 == earlyID }.count == 1)

        // Model the notification center removing the delivered request
        // from pending; the fake does not simulate any OS delivery.
        await center.removePendingNotificationRequests(withIdentifiers: [earlyID])
        for instant in [atReminder, after, after] {
            let reconciler = DefaultNotificationScheduler(center: center, calendar: calendar, now: { instant })
            await reconciler.rescheduleAll(habits: [early, late], completions: [])
            #expect(center.pending.count == 13)
            #expect(!center.pending.contains { $0.identifier == earlyID })
            #expect(center.pending.contains { $0.identifier == lateID })
        }
        #expect(center.addedIdentifiers.filter { $0 == earlyID }.count == 1)
        #expect(center.pending.contains { $0.identifier.hasSuffix(".2026-04-14") })
    }

    @Test("Elapsed reminder comparisons follow the supplied local time zone")
    func localReminderBoundary() async throws {
        let calendar = TestCalendar.paris
        // On this summer-time date, 9 AM Paris is 7 AM UTC.
        // UTC-only comparisons would wrongly treat it as upcoming.
        let before = TestCalendar.instant(calendar, 2026, 3, 29, 8, 59, 59)
        let atReminder = TestCalendar.instant(calendar, 2026, 3, 29, 9)
        let habit = Habit(
            name: "Walk", frequency: .daily, type: .binary,
            createdAt: TestCalendar.instant(calendar, 2026, 3, 1),
            remindersEnabled: true, reminderHour: 9
        )
        for (now, expected) in [(before, 7), (atReminder, 6)] {
            let center = FakeUserNotificationCenter()
            let scheduler = DefaultNotificationScheduler(center: center, calendar: calendar, now: { now })
            await scheduler.rescheduleAll(habits: [habit], completions: [])
            #expect(center.pending.count == expected)
            let trigger = try #require(center.pending.first?.trigger as? UNCalendarNotificationTrigger)
            #expect(trigger.dateComponents.timeZone == calendar.timeZone)
            let fireDate = try #require(calendar.date(from: trigger.dateComponents))
            #expect(fireDate > now)
        }
    }

    // MARK: - Lifecycle clearing

    @Test("Archived habits drop their pending requests")
    func archivedHabitCleared() async {
        let (scheduler, center) = makeScheduler()
        let active = makeHabit()
        await scheduler.rescheduleAll(habits: [active], completions: [])
        #expect(center.pending.count == 7)

        let archived = makeHabit(archivedOffset: -1)
        await scheduler.rescheduleAll(habits: [archived], completions: [])
        #expect(center.pending.isEmpty)
    }

    @Test("Toggling reminders off drops existing pending requests")
    func toggleOffCleared() async {
        let (scheduler, center) = makeScheduler()
        var habit = makeHabit()
        await scheduler.rescheduleAll(habits: [habit], completions: [])
        #expect(center.pending.count == 7)

        habit.remindersEnabled = false
        await scheduler.rescheduleAll(habits: [habit], completions: [])
        #expect(center.pending.isEmpty)
    }

    @Test("cancel(habitID:) removes requests scoped to that habit")
    func cancelScopedRemoval() async {
        let (scheduler, center) = makeScheduler()
        let a = makeHabit()
        let b = Habit(
            id: UUID(),
            name: "Read",
            frequency: .daily,
            type: .binary,
            createdAt: TestCalendar.day(-30),
            remindersEnabled: true,
            reminderHour: 21
        )
        await scheduler.rescheduleAll(habits: [a, b], completions: [])
        #expect(center.pending.count == 14)

        await scheduler.cancel(habitID: a.id)
        #expect(center.pending.count == 7)
        #expect(center.pending.allSatisfy { $0.identifier.contains(b.id.uuidString) })
    }

    // MARK: - Request shape

    @Test("Request identifier encodes habit id and ISO yyyy-MM-dd day")
    func identifierFormat() async throws {
        let (scheduler, center) = makeScheduler()
        let habit = makeHabit(frequency: .daily)
        await scheduler.rescheduleAll(habits: [habit], completions: [])
        let first = try #require(center.pending.first)
        let expectedPrefix = "kado.reminder.\(habit.id.uuidString)."
        #expect(first.identifier.hasPrefix(expectedPrefix))
        let suffix = String(first.identifier.dropFirst(expectedPrefix.count))
        // ISO yyyy-MM-dd is 10 chars with two dashes
        #expect(suffix.count == 10)
        #expect(suffix.filter { $0 == "-" }.count == 2)
    }

    @Test("Content carries category identifier and habit id in userInfo")
    func contentMetadata() async throws {
        let (scheduler, center) = makeScheduler()
        let habit = makeHabit(frequency: .daily)
        await scheduler.rescheduleAll(habits: [habit], completions: [])
        let first = try #require(center.pending.first)
        #expect(first.content.categoryIdentifier == "kado.habit")
        let storedID = first.content.userInfo["habitID"] as? String
        #expect(storedID == habit.id.uuidString)
    }

    @Test("Title is the habit name; body is empty when streak is zero")
    func contentWithoutStreak() async throws {
        let (scheduler, center) = makeScheduler()
        let habit = makeHabit(frequency: .daily)
        await scheduler.rescheduleAll(habits: [habit], completions: [])
        let first = try #require(center.pending.first)
        #expect(first.content.title == "Meditate")
        // No streak → no body text. Title alone renders the
        // habit name without the duplicate stacked line.
        #expect(first.content.body.isEmpty)
    }

    @Test("Body carries a streak nudge when streak is positive")
    func contentWithStreak() async throws {
        let (scheduler, center) = makeScheduler()
        let habit = makeHabit(frequency: .daily)
        let completions: [Completion] = (-4...(-1)).map {
            Completion(habitID: habit.id, date: TestCalendar.day($0))
        }
        await scheduler.rescheduleAll(habits: [habit], completions: completions)
        let first = try #require(center.pending.first)
        #expect(first.content.title == "Meditate")
        #expect(first.content.body.contains("day streak"))
        // Body must not duplicate the habit name — that's the title's job.
        #expect(!first.content.body.contains("Meditate"))
    }

    @Test("Trigger fires at the configured hour and minute")
    func triggerTime() async throws {
        let (scheduler, center) = makeScheduler()
        let habit = makeHabit(frequency: .daily, reminderHour: 8, reminderMinute: 30)
        await scheduler.rescheduleAll(habits: [habit], completions: [])
        let first = try #require(center.pending.first)
        let trigger = try #require(first.trigger as? UNCalendarNotificationTrigger)
        #expect(trigger.dateComponents.hour == 8)
        #expect(trigger.dateComponents.minute == 30)
        #expect(trigger.repeats == false)
    }

    // MARK: - Authorization

    @Test("requestAuthorizationIfNeeded asks when status is notDetermined")
    func requestAuthWhenUndetermined() async {
        let (scheduler, center) = makeScheduler()
        center.stubbedAuthorizationStatus = .notDetermined
        center.stubbedStatusAfterRequest = .authorized
        let result = await scheduler.requestAuthorizationIfNeeded()
        #expect(center.authorizationRequests.count == 1)
        #expect(result == .authorized)
    }

    @Test("requestAuthorizationIfNeeded is a no-op once decided")
    func requestAuthAlreadyDenied() async {
        let (scheduler, center) = makeScheduler()
        center.stubbedAuthorizationStatus = .denied
        let result = await scheduler.requestAuthorizationIfNeeded()
        #expect(center.authorizationRequests.isEmpty)
        #expect(result == .denied)
    }
}
