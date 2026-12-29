import Foundation
import SwiftData
import Testing
@testable import Kado
import KadoCore

@Suite("CompleteHabitIntent")
@MainActor
struct CompleteHabitIntentTests {
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(versionedSchema: KadoSchemaV5.self)
        return try ModelContainer(
            for: schema,
            migrationPlan: KadoMigrationPlan.self,
            configurations: ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: true
            )
        )
    }

    private func insert(
        _ habit: HabitRecord,
        into container: ModelContainer
    ) throws {
        container.mainContext.insert(habit)
        try container.mainContext.save()
    }

    @Test("Completes a binary habit due today")
    func togglesBinary() throws {
        let container = try makeContainer()
        let habit = HabitRecord(name: "Meditate", frequency: .daily, type: .binary)
        try insert(habit, into: container)

        let outcome = try CompleteHabitIntent.apply(
            habitID: habit.id,
            in: container.mainContext,
            calendar: .current,
            now: .now
        )

        #expect(outcome == .toggledOn)
        let completions = try container.mainContext.fetch(
            FetchDescriptor<CompletionRecord>()
        )
        #expect(completions.count == 1)
        #expect(completions.first?.habit?.id == habit.id)
    }

    @Test("Shortcut intent defaults to completion; widget can opt into toggle")
    func initializerDefaultsToMarkDone() {
        let entity = HabitEntity(id: UUID(), name: "Read", colorRaw: "sage")
        #expect(CompleteHabitIntent(habit: entity).toggleCompletion == false)
        #expect(CompleteHabitIntent(habit: entity, toggleCompletion: true).toggleCompletion == true)
    }

    @Test("Repeated Complete Habit calls retain one record with the original identity and note")
    func repeatedCompletionIsIdempotent() throws {
        let calendar = TestCalendar.utc
        let now = TestCalendar.instant(calendar, 2026, 8, 11, 8, 0)
        let later = TestCalendar.instant(calendar, 2026, 8, 11, 16, 0)
        let container = try makeContainer()
        let habit = HabitRecord(name: "Stretch", frequency: .daily, type: .binary)
        try insert(habit, into: container)

        let first = try CompleteHabitIntent.apply(
            habitID: habit.id, in: container.mainContext, calendar: calendar, now: now
        )
        let stored = try #require(habit.completions?.first)
        let originalID = stored.id
        stored.note = "After breakfast"
        try container.mainContext.save()

        for _ in 0..<3 {
            let repeated = try CompleteHabitIntent.apply(
                habitID: habit.id, in: container.mainContext, calendar: calendar, now: later
            )
            #expect(repeated == .alreadyCompleted)
        }

        #expect(first == .toggledOn)
        let completions = try container.mainContext.fetch(FetchDescriptor<CompletionRecord>())
        #expect(completions.count == 1)
        #expect(completions.first?.id == originalID)
        #expect(completions.first?.date == now)
        #expect(completions.first?.note == "After breakfast")
        #expect(completions.first?.value == 1)
        #expect(!container.mainContext.hasChanges)
    }

    @Test("Explicit toggle mode retains the widget's repeat-to-undo behavior")
    func explicitToggleRestoresOriginalBehavior() throws {
        let calendar = TestCalendar.utc
        let now = TestCalendar.instant(calendar, 2026, 8, 11)
        let container = try makeContainer()
        let habit = HabitRecord(name: "Stretch", frequency: .daily, type: .binary)
        try insert(habit, into: container)

        let first = try CompleteHabitIntent.apply(
            habitID: habit.id, in: container.mainContext, calendar: calendar,
            now: now, toggleCompletion: true
        )
        let second = try CompleteHabitIntent.apply(
            habitID: habit.id, in: container.mainContext, calendar: calendar,
            now: now, toggleCompletion: true
        )

        #expect(first == .toggledOn)
        #expect(second == .toggledOff)
        let completions = try container.mainContext.fetch(FetchDescriptor<CompletionRecord>())
        #expect(completions.isEmpty, "Explicit toggle can undo an existing completion")
    }

    @Test("Complete Habit promotes a note-only record; explicit toggle preserves the note")
    func noteOnlyCompletionPreservesIdentity() throws {
        let calendar = TestCalendar.utc
        let now = TestCalendar.instant(calendar, 2026, 8, 11)
        let container = try makeContainer()
        let habit = HabitRecord(name: "Read", frequency: .daily, type: .binary)
        try insert(habit, into: container)
        let existing = CompletionRecord(date: now, value: 0, note: "Chapter one", habit: habit)
        let originalID = existing.id
        container.mainContext.insert(existing)
        try container.mainContext.save()

        let marked = try CompleteHabitIntent.apply(
            habitID: habit.id, in: container.mainContext, calendar: calendar, now: now
        )
        let repeated = try CompleteHabitIntent.apply(
            habitID: habit.id, in: container.mainContext, calendar: calendar, now: now
        )
        #expect(marked == .toggledOn)
        #expect(repeated == .alreadyCompleted)
        #expect(existing.value == 1)

        let undone = try CompleteHabitIntent.apply(
            habitID: habit.id, in: container.mainContext, calendar: calendar,
            now: now, toggleCompletion: true
        )
        #expect(undone == .toggledOff)
        let completions = try container.mainContext.fetch(FetchDescriptor<CompletionRecord>())
        #expect(completions.count == 1)
        #expect(completions.first?.id == originalID)
        #expect(completions.first?.note == "Chapter one")
        #expect(completions.first?.value == 0)
    }

    @Test("Completing on the next logical day creates a new record without altering yesterday")
    func nextLogicalDayCanCompleteAgain() throws {
        let calendar = TestCalendar.utc
        let day = TestCalendar.instant(calendar, 2026, 8, 11)
        let nextDay = TestCalendar.instant(calendar, 2026, 8, 12)
        let container = try makeContainer()
        let habit = HabitRecord(name: "Read", frequency: .daily, type: .binary)
        try insert(habit, into: container)

        let first = try CompleteHabitIntent.apply(
            habitID: habit.id, in: container.mainContext, calendar: calendar, now: day
        )
        let second = try CompleteHabitIntent.apply(
            habitID: habit.id, in: container.mainContext, calendar: calendar, now: nextDay
        )

        #expect(first == .toggledOn)
        #expect(second == .toggledOn)
        let completions = try container.mainContext.fetch(FetchDescriptor<CompletionRecord>())
        #expect(completions.count == 2)
        #expect(Set(completions.map(\.date)) == Set([day, nextDay]))
        #expect(completions.allSatisfy { $0.value == 1 })
    }

    @Test("Counter habit returns opensApp and writes nothing")
    func counterOpensApp() throws {
        let container = try makeContainer()
        let habit = HabitRecord(
            name: "Water",
            frequency: .daily,
            type: .counter(target: 8)
        )
        try insert(habit, into: container)

        let outcome = try CompleteHabitIntent.apply(
            habitID: habit.id,
            in: container.mainContext,
            calendar: .current,
            now: .now
        )

        #expect(outcome == .opensApp)
        let completions = try container.mainContext.fetch(
            FetchDescriptor<CompletionRecord>()
        )
        #expect(completions.isEmpty)
    }

    @Test("Timer habit returns opensApp and writes nothing")
    func timerOpensApp() throws {
        let container = try makeContainer()
        let habit = HabitRecord(
            name: "Read",
            frequency: .daily,
            type: .timer(targetSeconds: 25 * 60)
        )
        try insert(habit, into: container)

        let outcome = try CompleteHabitIntent.apply(
            habitID: habit.id,
            in: container.mainContext,
            calendar: .current,
            now: .now
        )

        #expect(outcome == .opensApp)
    }

    @Test("Repeated Complete Habit for a negative habit retains the logged slip")
    func negativeIsIdempotent() throws {
        let calendar = TestCalendar.utc
        let now = TestCalendar.instant(calendar, 2026, 8, 11)
        let container = try makeContainer()
        let habit = HabitRecord(name: "No snack", frequency: .daily, type: .negative)
        try insert(habit, into: container)

        let outcome = try CompleteHabitIntent.apply(
            habitID: habit.id,
            in: container.mainContext,
            calendar: calendar,
            now: now
        )

        #expect(outcome == .toggledOn)
        let repeated = try CompleteHabitIntent.apply(
            habitID: habit.id,
            in: container.mainContext,
            calendar: calendar,
            now: now
        )
        #expect(repeated == .alreadyCompleted)
        let completions = try container.mainContext.fetch(FetchDescriptor<CompletionRecord>())
        #expect(completions.count == 1)
        #expect(completions.first?.value == 1)
    }

    // MARK: - Dialog content

    @Test("Dialog after toggle-on reads 'Marked X as done'")
    func dialogToggleOn() {
        let dialog = CompleteHabitIntent.dialog(for: .toggledOn, habitName: "Meditate")
        #expect(String(describing: dialog).contains("Meditate"))
        #expect(String(describing: dialog).contains("done"))
    }

    @Test("Dialog after toggle-off reads 'Unmarked X'")
    func dialogToggleOff() {
        let dialog = CompleteHabitIntent.dialog(for: .toggledOff, habitName: "Meditate")
        #expect(String(describing: dialog).contains("Unmarked"))
        #expect(String(describing: dialog).contains("Meditate"))
    }

    @Test("Dialog for an already completed habit does not say it was unmarked")
    func dialogAlreadyCompleted() {
        let dialog = CompleteHabitIntent.dialog(for: .alreadyCompleted, habitName: "Meditate")
        #expect(String(describing: dialog).contains("Meditate"))
        #expect(String(describing: dialog).contains("already"))
    }

    @Test("Dialog for opensApp mentions the habit and the app name")
    func dialogOpensApp() {
        let dialog = CompleteHabitIntent.dialog(for: .opensApp, habitName: "Water")
        #expect(String(describing: dialog).contains("Water"))
        #expect(String(describing: dialog).contains("Kadō"))
    }

    @Test("Unknown habit ID throws habitNotFound")
    func unknownHabitThrows() throws {
        let container = try makeContainer()
        let phantom = UUID()

        #expect(throws: CompleteHabitIntent.IntentError.self) {
            _ = try CompleteHabitIntent.apply(
                habitID: phantom,
                in: container.mainContext,
                calendar: .current,
                now: .now
            )
        }
    }

    @Test("Archived habit is refused")
    func archivedHabitThrows() throws {
        let container = try makeContainer()
        let habit = HabitRecord(
            name: "Past",
            frequency: .daily,
            type: .binary,
            archivedAt: .now
        )
        try insert(habit, into: container)

        #expect(throws: CompleteHabitIntent.IntentError.self) {
            _ = try CompleteHabitIntent.apply(
                habitID: habit.id,
                in: container.mainContext,
                calendar: .current,
                now: .now
            )
        }
    }

}
