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
