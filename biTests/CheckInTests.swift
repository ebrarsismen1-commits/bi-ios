import Foundation
import Testing
@testable import bi

struct CheckInTests {
    /// The keys of the `count` days ending on `today`, newest first.
    private func keys(_ today: String, _ count: Int) -> [String] {
        var keys = [today]
        while keys.count < count { keys.append(DayKey.previous(keys[keys.count - 1])) }
        return keys
    }

    @Test func daysSavedBeforeTheCheckInStillLoad() throws {
        let old = #"{"done":["su"],"mood":"iyi","note":"","meals":[],"workouts":[],"water":3}"#
        let log = try JSONDecoder().decode(DayLog.self, from: Data(old.utf8))
        #expect(log.sleepHours == nil && log.energy == nil && log.stress == nil)
        #expect(log.water == 3)
    }

    @Test func theCheckInSurvivesASaveAndLoad() throws {
        var log = DayLog()
        log.sleepHours = 7
        log.energy = .high
        log.stress = .low
        let back = try JSONDecoder().decode(DayLog.self, from: JSONEncoder().encode(log))
        #expect(back == log)
    }

    @Test func waterAndWalkingTickTheirHabits() {
        let habits = Catalog.habits
        var log = DayLog()
        log.water = DayLog.waterGoal - 1
        #expect(log.tickingMetHabits(habits).done.isEmpty)
        log.water = DayLog.waterGoal
        log.workouts = [Workout(kind: .yuruyus, minutes: 12, tempo: .orta, kcal: 48),
                        Workout(kind: .kosu, minutes: 8, tempo: .orta, kcal: 80)]
        #expect(Set(log.tickingMetHabits(habits).done) == ["su", "yuru"])
        // Yoga is not walking.
        log.workouts = [Workout(kind: .yoga, minutes: 40, tempo: .orta, kcal: 120)]
        #expect(log.tickingMetHabits(habits).done == ["su"])
    }

    @Test func habitsThePersonDoesNotHaveAreNotTicked() {
        var log = DayLog()
        log.water = 10
        #expect(log.tickingMetHabits([Habit(id: "cilt", title: "Cilt", area: .bakim)]).done.isEmpty)
    }

    @Test func aHabitAlreadyTickedIsNotAddedTwice() {
        var log = DayLog()
        log.done = ["su"]
        log.water = 9
        #expect(log.tickingMetHabits(Catalog.habits).done == ["su"])
    }

    @Test func theWeekIsComparedWithTheOneBefore() {
        let today = "2026-12-07"
        let days = keys(today, 14)
        var state = UserState()
        for key in days.prefix(7) {
            var log = DayLog()
            log.sleepHours = 8
            log.mood = .iyi
            log.water = 6
            state.days[key] = log
        }
        for key in days.suffix(7) {
            var log = DayLog()
            log.sleepHours = 6
            log.mood = .eh
            log.stress = .high
            log.water = 4
            state.days[key] = log
        }
        let summary = WeekSummary.make(state, today: today)
        let rows = Dictionary(uniqueKeysWithValues: summary.rows.map { ($0.title, $0) })
        #expect(rows["Ortalama uyku"]?.value == "8 sa")
        #expect(rows["Ortalama uyku"]?.previous == "6 sa")
        #expect(rows["İyi hissettiğin gün"]?.value == "7")
        #expect(rows["İyi hissettiğin gün"]?.previous == "0")
        // Stress was logged only last week, so this week has no stress row.
        #expect(rows["Stresin çok olduğu gün"] == nil)
        #expect(rows["Günde ortalama su"]?.value == "6 bardak")
    }

    @Test func aFirstWeekHasNothingToCompareWith() {
        var state = UserState()
        var log = DayLog()
        log.sleepHours = 7
        state.days["2026-12-07"] = log
        let summary = WeekSummary.make(state, today: "2026-12-07")
        #expect(summary.rows.map(\.title) == ["Ortalama uyku"])
        #expect(summary.rows[0].previous == nil)
    }

    @Test func sleepAndMoodSpeakOnlyWithEnoughDays() {
        let today = "2026-12-07"
        let days = keys(today, 6)
        var state = UserState()
        for (index, key) in days.enumerated() {
            var log = DayLog()
            log.sleepHours = index.isMultiple(of: 2) ? 8 : 5
            log.mood = index.isMultiple(of: 2) ? .harika : .kotu
            state.days[key] = log
        }
        #expect(WeekSummary.sleepAndMood(state, today: today)?.contains("7 saat ve üstü") == true)
        // One short night fewer: not enough to say anything.
        state.days[days[5]] = DayLog()
        #expect(WeekSummary.sleepAndMood(state, today: today) == nil)
    }

    @Test func everyFoodNameIsUnique() {
        #expect(Set(Catalog.foods.map(\.name)).count == Catalog.foods.count)
    }
}
