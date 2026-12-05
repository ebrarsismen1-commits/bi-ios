import Foundation
import Testing
@testable import bi

struct UserStateTests {
    private func state(doneOn days: [String]) -> UserState {
        var state = UserState()
        for day in days { state.days[day] = DayLog(done: ["su"]) }
        return state
    }

    @Test func previousDayCrossesMonthAndYear() {
        #expect(DayKey.previous("2026-12-06") == "2026-12-05")
        #expect(DayKey.previous("2026-03-01") == "2026-02-28")
        #expect(DayKey.previous("2027-01-01") == "2026-12-31")
    }

    @Test func streakCountsDaysInARow() {
        let state = state(doneOn: ["2026-12-04", "2026-12-05", "2026-12-06"])
        #expect(state.streak(today: "2026-12-06") == 3)
    }

    @Test func anEmptyTodayDoesNotBreakTheStreak() {
        let state = state(doneOn: ["2026-12-04", "2026-12-05"])
        #expect(state.streak(today: "2026-12-06") == 2)
    }

    @Test func aMissedDayEndsTheStreak() {
        let state = state(doneOn: ["2026-12-03", "2026-12-05"])
        #expect(state.streak(today: "2026-12-06") == 1)
        #expect(UserState().streak(today: "2026-12-06") == 0)
    }

    @Test func dropsAddUpEveryHabitDone() {
        var state = UserState()
        state.days["2026-12-05"] = DayLog(done: ["su", "yuru"])
        state.days["2026-12-06"] = DayLog(done: ["su"])
        #expect(state.drops == 3)
    }

    @Test func lastWeekIsSevenDaysOldestFirst() {
        let state = state(doneOn: ["2026-11-30", "2026-12-06"])
        let week = state.lastWeek(today: "2026-12-06")
        #expect(week.count == 7)
        #expect(week.first?.done == ["su"])
        #expect(week.last?.done == ["su"])
    }

    @Test func anOlderDayLogStillDecodes() throws {
        let stored = Data(#"{"done":["su"],"note":"eski kayıt"}"#.utf8)
        let log = try JSONDecoder().decode(DayLog.self, from: stored)
        #expect(log.done == ["su"])
        #expect(log.meals.isEmpty)
        #expect(log.water == 0)
    }

    @Test func dayTotalsAddMealsAndWorkouts() {
        var log = DayLog()
        log.meals = [Meal(kind: .ogle, title: "Pilav", kcal: 240), Meal(kind: .ara, title: "Elma", kcal: nil)]
        log.workouts = [Workout(kind: .pilates, minutes: 20, tempo: .orta, kcal: 100)]
        #expect(log.kcalEaten == 240)
        #expect(log.kcalBurned == 100)
        #expect(log.activeMinutes == 20)
    }

    @Test func workoutEstimateScalesWithTempo() {
        #expect(WorkoutKind.pilates.estimate(minutes: 20, tempo: .orta) == 100)
        #expect(WorkoutKind.pilates.estimate(minutes: 20, tempo: .yogun) == 130)
        #expect(WorkoutKind.yuruyus.estimate(minutes: 10, tempo: .hafif) == 32)
    }

    @Test func daysBetweenKeys() {
        #expect(DayKey.days(from: "2026-12-06", to: "2026-12-06") == 0)
        #expect(DayKey.days(from: "2026-11-23", to: "2026-12-06") == 13)
        #expect(DayKey.days(from: "bozuk", to: "2026-12-06") == nil)
    }

    @Test func calorieTargetRefusesUnsafeValues() {
        #expect(AppModel.isAcceptableCalorieTarget(900) == false)
        #expect(AppModel.isAcceptableCalorieTarget(1200))
        #expect(AppModel.isAcceptableCalorieTarget(1900))
        #expect(AppModel.isAcceptableCalorieTarget(6000) == false)
    }

    @Test func stateSurvivesEncoding() throws {
        var state = UserState()
        state.nickname = "papatya"
        state.areas = [.hareket, .zihin]
        state.habits = [Catalog.habits[0]]
        state.days["2026-12-06"] = DayLog(done: ["su"], mood: .iyi, note: "iyi bir gün")
        let decoded = try JSONDecoder().decode(UserState.self, from: JSONEncoder().encode(state))
        #expect(decoded == state)
    }
}
