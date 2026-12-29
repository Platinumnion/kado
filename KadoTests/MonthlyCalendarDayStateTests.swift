import Foundation
import KadoCore
import Testing
@testable import Kado

@Suite("Monthly calendar counter target display")
struct MonthlyCalendarDayStateTests {
    private let calendar = TestCalendar.utc

    private func habit(
        _ type: HabitType = .counter(target: 8),
        frequency: Frequency = .daily,
        createdOffset: Int = -10
    ) -> Habit {
        Habit(
            name: "Test", frequency: frequency, type: type,
            createdAt: TestCalendar.day(createdOffset)
        )
    }

    private func completion(
        _ habit: Habit, _ value: Double,
        dayOffset: Int = 0, note: String? = nil
    ) -> Completion {
        Completion(habitID: habit.id, date: TestCalendar.day(dayOffset), value: value, note: note)
    }

    private func state(
        _ habit: Habit, _ completions: [Completion],
        dayOffset: Int = 0, enabled: Bool = true
    ) -> MonthlyCalendarDayState {
        MonthlyCalendarDayState.resolve(
            habit: habit, completions: completions,
            day: calendar.startOfDay(for: TestCalendar.day(dayOffset)),
            today: calendar.startOfDay(for: TestCalendar.referenceDate),
            calendar: calendar,
            frequencyEvaluator: DefaultFrequencyEvaluator(calendar: calendar),
            requiresCounterTarget: enabled
        )
    }

    @Test("The default is the original calendar; a recorded 6 of 8 is full")
    func defaultPreservesLegacy() {
        let h = habit()
        #expect(CounterCalendarDefaults.defaultValue == false)
        #expect(state(h, [completion(h, 6)], enabled: CounterCalendarDefaults.defaultValue) == .completed)
        #expect(state(h, [completion(h, 6)]) == .partial)
    }

    @Test("Target-relative calendar distinguishes missing, partial, met and exceeded")
    func thresholds() {
        let h = habit()
        #expect(state(h, []) == .missed)
        #expect(state(h, [completion(h, 0, note: "Note only")]) == .missed)
        #expect(state(h, [completion(h, 1)]) == .partial)
        #expect(state(h, [completion(h, 7)]) == .partial)
        #expect(state(h, [completion(h, 8)]) == .completed)
        #expect(state(h, [completion(h, 12)]) == .completed)
    }

    @Test("Only positive values for this habit on this day count toward its target")
    func sumsOnlyMatchingDay() {
        let h = habit()
        let other = habit()
        let rows = [
            completion(h, 3), completion(h, 4), completion(h, 50, dayOffset: -1),
            completion(h, 0, note: "Keep me"), completion(h, -2), completion(other, 50)
        ]
        #expect(state(h, rows) == .partial)
        #expect(state(h, rows + [completion(h, 1)]) == .completed)
    }

    @Test("Existing timer, binary and negative states are unaffected")
    func otherTypes() {
        for h in [habit(.binary), habit(.timer(targetSeconds: 100))] {
            #expect(state(h, [completion(h, 1)]) == .completed)
            #expect(state(h, []) == .missed)
        }
        let negative = habit(.negative)
        #expect(state(negative, []) == .completed)
        #expect(state(negative, [completion(negative, 1)]) == .missed)
    }

    @Test("Future, paused, pre-start, non-due and archived states retain precedence")
    func lifecycle() {
        var h = habit()
        h.pauses = [HabitPause(start: TestCalendar.day(-1), resume: TestCalendar.day(1), calendar: calendar)]
        #expect(state(h, [completion(h, 8)]) == .paused)
        #expect(state(h, [completion(h, 8, dayOffset: 2)], dayOffset: 2) == .future)
        let fresh = habit(createdOffset: 0)
        #expect(state(fresh, [], dayOffset: -1) == .beforeStart)
        let tuesday = habit(frequency: .specificDays([.tuesday]))
        #expect(state(tuesday, []) == .nonDue) // Monday
        #expect(state(tuesday, [completion(tuesday, 2)]) == .partial)
        var archived = habit()
        archived.archivedAt = TestCalendar.day(-1)
        #expect(state(archived, []) == .nonDue)
    }

    @Test("Historical values stay intact and are shown against the current target")
    func targetEdit() {
        var h = habit()
        let past = completion(h, 6, dayOffset: -2)
        #expect(state(h, [past], dayOffset: -2) == .partial)
        h.type = .counter(target: 6)
        #expect(state(h, [past], dayOffset: -2) == .completed)
        #expect(past.value == 6)
    }

    @Test("Invalid imported targets retain their original presentation")
    func invalidTarget() {
        for target in [0.0, -1.0, .nan, .infinity] {
            let h = habit(.counter(target: target))
            #expect(state(h, [completion(h, 1)]) == .completed)
            #expect(state(h, []) == .missed)
        }
    }

    @Test("Display-only choice leaves the existing streak counting recorded progress")
    func streakIsIndependent() {
        let h = habit()
        let rows = [completion(h, 6), completion(h, 2, dayOffset: -1)]
        let streak = DefaultStreakCalculator(calendar: calendar)
        #expect(state(h, rows) == .partial)
        #expect(state(h, rows, dayOffset: -1) == .partial)
        #expect(streak.current(for: h, completions: rows, asOf: TestCalendar.referenceDate) == 2)
        #expect(streak.best(for: h, completions: rows, asOf: TestCalendar.referenceDate) == 2)
    }
}
