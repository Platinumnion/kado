import Testing
import Foundation
import SwiftData
@testable import Kado
import KadoCore

@Suite("KadoSchema + KadoMigrationPlan")
@MainActor
struct KadoSchemaTests {
    @Test("V1 version identifier is 1.0.0")
    func v1Version() {
        #expect(KadoSchemaV1.versionIdentifier == Schema.Version(1, 0, 0))
    }

    @Test("V2 version identifier is 2.0.0")
    func v2Version() {
        #expect(KadoSchemaV2.versionIdentifier == Schema.Version(2, 0, 0))
    }

    @Test("V3 version identifier is 3.0.0")
    func v3Version() {
        #expect(KadoSchemaV3.versionIdentifier == Schema.Version(3, 0, 0))
    }

    @Test("V4 version identifier is 4.0.0")
    func v4Version() {
        #expect(KadoSchemaV4.versionIdentifier == Schema.Version(4, 0, 0))
    }

    @Test("V5 version identifier is 5.0.0")
    func v5Version() {
        #expect(KadoSchemaV5.versionIdentifier == Schema.Version(5, 0, 0))
    }

    @Test("V6 version identifier is 6.0.0")
    func v6Version() {
        #expect(KadoSchemaV6.versionIdentifier == Schema.Version(6, 0, 0))
    }

    @Test("Migration plan declares five successive lightweight stages")
    func migrationPlanShape() {
        #expect(KadoMigrationPlan.schemas.count == 6)
        #expect(KadoMigrationPlan.stages.count == 5)
    }

    @Test("In-memory ModelContainer constructs from the current (V6) schema")
    func containerBuildsFromPlan() throws {
        let schema = Schema(versionedSchema: KadoSchemaV6.self)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: KadoMigrationPlan.self,
            configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        )
        let habit = HabitRecord(name: "Smoke")
        container.mainContext.insert(habit)
        try container.mainContext.save()
        let fetched = try container.mainContext.fetch(FetchDescriptor<HabitRecord>())
        #expect(fetched.count == 1)
    }

    @Test("Lightweight migration from V1 populates default color and icon")
    func v1ToV2Migration() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("migration-test-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }

        // Step 1: open a V1 store at the temp URL and insert a habit.
        do {
            let schema = Schema(versionedSchema: KadoSchemaV1.self)
            let config = ModelConfiguration(schema: schema, url: url)
            let container = try ModelContainer(
                for: schema,
                migrationPlan: nil,
                configurations: config
            )
            let habit = KadoSchemaV1.HabitRecord(name: "Pre-migration habit")
            container.mainContext.insert(habit)
            try container.mainContext.save()
        }

        // Step 2: reopen as V2 + migration plan; lightweight migration runs.
        let schema = Schema(versionedSchema: KadoSchemaV2.self)
        let config = ModelConfiguration(schema: schema, url: url)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: KadoMigrationPlan.self,
            configurations: config
        )
        let habits = try container.mainContext.fetch(FetchDescriptor<KadoSchemaV2.HabitRecord>())
        #expect(habits.count == 1)
        let habit = try #require(habits.first)
        #expect(habit.name == "Pre-migration habit")
        #expect(habit.color == .blue)
        #expect(habit.icon == HabitIcon.default)
    }

    @Test("Lightweight migration from V2 populates default reminder fields")
    func v2ToV3Migration() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("migration-test-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }

        // Step 1: seed a V2 store.
        do {
            let schema = Schema(versionedSchema: KadoSchemaV2.self)
            let config = ModelConfiguration(schema: schema, url: url)
            let container = try ModelContainer(
                for: schema,
                migrationPlan: nil,
                configurations: config
            )
            let habit = KadoSchemaV2.HabitRecord(name: "V2 habit", color: .orange)
            container.mainContext.insert(habit)
            try container.mainContext.save()
        }

        // Step 2: reopen as V3; lightweight stage fills reminder defaults.
        let schema = Schema(versionedSchema: KadoSchemaV3.self)
        let config = ModelConfiguration(schema: schema, url: url)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: KadoMigrationPlan.self,
            configurations: config
        )
        let habits = try container.mainContext.fetch(FetchDescriptor<KadoSchemaV3.HabitRecord>())
        #expect(habits.count == 1)
        let habit = try #require(habits.first)
        #expect(habit.name == "V2 habit")
        #expect(habit.color == .orange)
        #expect(habit.remindersEnabled == false)
        #expect(habit.reminderHour == 9)
        #expect(habit.reminderMinute == 0)
    }

    @Test("Lightweight migration from V3 populates default sortOrder")
    func v3ToV4Migration() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("migration-test-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }

        // Step 1: seed a V3 store.
        do {
            let schema = Schema(versionedSchema: KadoSchemaV3.self)
            let config = ModelConfiguration(schema: schema, url: url)
            let container = try ModelContainer(
                for: schema,
                migrationPlan: nil,
                configurations: config
            )
            let habit = KadoSchemaV3.HabitRecord(name: "V3 habit", color: .green)
            container.mainContext.insert(habit)
            try container.mainContext.save()
        }

        // Step 2: reopen as V4; lightweight stage fills sortOrder default.
        let schema = Schema(versionedSchema: KadoSchemaV4.self)
        let config = ModelConfiguration(schema: schema, url: url)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: KadoMigrationPlan.self,
            configurations: config
        )
        let habits = try container.mainContext.fetch(FetchDescriptor<KadoSchemaV4.HabitRecord>())
        #expect(habits.count == 1)
        let habit = try #require(habits.first)
        #expect(habit.name == "V3 habit")
        #expect(habit.color == .green)
        #expect(habit.sortOrder == 0)
    }

    @Test("V5 migration preserves habit metadata, pauses and completion history")
    func v5ToV6Migration() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("description-migration-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("habit.store")
        let habitID = UUID()
        let completionID = UUID()
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let calendar = Calendar(identifier: .gregorian)
        let pause = HabitPause(start: date, resume: nil, calendar: calendar)

        do {
            let schema = Schema(versionedSchema: KadoSchemaV5.self)
            let config = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
            let container = try ModelContainer(for: schema, configurations: config)
            let habit = KadoSchemaV5.HabitRecord(
                id: habitID, name: "Run", frequency: .everyNDays(3), type: .counter(target: 4),
                createdAt: date, color: .orange, icon: "figure.run",
                remindersEnabled: true, reminderHour: 8, reminderMinute: 15,
                sortOrder: 2, pauses: [pause]
            )
            container.mainContext.insert(habit)
            container.mainContext.insert(KadoSchemaV5.CompletionRecord(
                id: completionID, date: date, value: 3, note: "Daily note", habit: habit
            ))
            try container.mainContext.save()
        }

        let schema = Schema(versionedSchema: KadoSchemaV6.self)
        let config = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, migrationPlan: KadoMigrationPlan.self, configurations: config)
        let habit = try #require(container.mainContext.fetch(FetchDescriptor<HabitRecord>()).first)
        #expect(habit.id == habitID)
        #expect(habit.name == "Run")
        #expect(habit.frequency == .everyNDays(3))
        #expect(habit.type == .counter(target: 4))
        #expect(habit.createdAt == date)
        #expect(habit.color == .orange)
        #expect(habit.icon == "figure.run")
        #expect(habit.remindersEnabled)
        #expect(habit.reminderHour == 8)
        #expect(habit.reminderMinute == 15)
        #expect(habit.sortOrder == 2)
        #expect(habit.pauses == [pause])
        #expect(habit.habitDescription == nil)
        #expect(habit.snapshot.habitDescription == nil)
        let completion = try #require(habit.completions?.first)
        #expect(completion.id == completionID)
        #expect(completion.date == date)
        #expect(completion.value == 3.0)
        #expect(completion.note == "Daily note")
        #expect(completion.habit?.id == habitID)

        habit.habitDescription = "Run a little farther"
        try container.mainContext.save()
        let readContext = ModelContext(container)
        let saved = try #require(readContext.fetch(FetchDescriptor<HabitRecord>()).first)
        #expect(saved.habitDescription == "Run a little farther")
        #expect(saved.snapshot.habitDescription == saved.habitDescription)
    }

    @Test("A migrated symbol and an edited emoji survive reopening the same store")
    func mixedIconsSurviveReopen() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("habits.store")
        let id = UUID()
        do {
            let schema = Schema(versionedSchema: KadoSchemaV4.self)
            let config = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
            let container = try ModelContainer(for: schema, configurations: config)
            let run = KadoSchemaV4.HabitRecord(id: id, name: "Run", icon: "figure.run")
            container.mainContext.insert(run)
            container.mainContext.insert(KadoSchemaV4.CompletionRecord(habit: run))
            container.mainContext.insert(KadoSchemaV4.HabitRecord(name: "Read", icon: "book.closed"))
            try container.mainContext.save()
        }

        let schema = Schema(versionedSchema: KadoSchemaV6.self)
        let config = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        let emoji = "🏃🏽‍♀️"
        do {
            let container = try ModelContainer(for: schema, migrationPlan: KadoMigrationPlan.self, configurations: config)
            let habits = try container.mainContext.fetch(FetchDescriptor<HabitRecord>())
            let run = try #require(habits.first { $0.id == id })
            #expect(run.icon == "figure.run")
            #expect(run.habitDescription == nil)
            run.icon = emoji
            run.habitDescription = "Run outside"
            try container.mainContext.save()
        }

        let reopened = try ModelContainer(for: schema, migrationPlan: KadoMigrationPlan.self, configurations: config)
        let habits = try reopened.mainContext.fetch(FetchDescriptor<HabitRecord>())
        let run = try #require(habits.first { $0.id == id })
        #expect(run.snapshot.icon == emoji)
        #expect(run.snapshot.habitDescription == "Run outside")
        #expect(run.completions?.count == 1)
        #expect(habits.first { $0.name == "Read" }?.snapshot.icon == "book.closed")
    }
}
