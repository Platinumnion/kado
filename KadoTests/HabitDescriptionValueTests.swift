import Foundation
import Testing
import KadoCore

@Suite("Habit description values")
struct HabitDescriptionValueTests {
    @Test("Blank description is absent and intentional nonblank spacing is preserved")
    func normalization() {
        let blankValues: [String?] = [nil, "", " \n\t ", "\u{00A0}"]
        for input in blankValues {
            #expect(Habit.normalizedDescription(input) == nil)
        }
        let text = "  Go outside, \"slowly\".\nÀ renouveler 🍃\n"
        #expect(Habit.normalizedDescription(text) == text)
    }

    @Test("Description travels through value backup without modifying the completion note")
    func descriptionAndDailyNoteAreIndependent() throws {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let description = "Context, \"quoted\"\nAprès le café ☕"
        let habit = Habit(name: "Read", frequency: .daily, type: .binary,
                          createdAt: date, habitDescription: description)
        let completion = Completion(habitID: habit.id, date: date, value: 1, note: "Daily note")
        let backup = HabitBackup(habit: habit, completions: [completion])
        #expect(backup.habitDescription == description)
        #expect(backup.habitSnapshot.habitDescription == description)
        #expect(backup.completionSnapshots.first?.note == "Daily note")

        let document = BackupDocument(exportedAt: date, appVersion: "test", habits: [backup])
        let json = try JSONDecoder().decode(BackupDocument.self, from: JSONEncoder().encode(document))
        #expect(json == document)
        let csv = CSVBackupCoder()
        #expect(try csv.decode(csv.encode(document)).habits == document.habits)
    }

    @Test("Current and old backup descriptions distinguish an explicit clear from absence")
    func descriptionPresence() throws {
        let habit = Habit(name: "Read", frequency: .daily, type: .binary, createdAt: .now)
        let current = HabitBackup(habit: habit, completions: [])
        #expect(current.habitDescription == "")
        #expect(current.habitSnapshot.habitDescription == nil)
        var legacy = current
        legacy.habitDescription = nil
        let serialized = try JSONEncoder().encode(legacy)
        let decoded = try JSONDecoder().decode(HabitBackup.self, from: serialized)
        #expect(decoded.habitDescription == nil)
        #expect(decoded.habitSnapshot.habitDescription == nil)
    }
}
