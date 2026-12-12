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

    @Test func calorieEstimateFollowsTheGoal() {
        func kcal(_ goal: WeightGoal) -> Int? {
            CalorieEstimate.target(age: 25, heightCm: 165, weightKg: 60, activity: .orta, goal: goal)?.kcal
        }
        #expect(kcal(.koru) == 1850)
        #expect(kcal(.ver) == 1450)
        #expect(kcal(.al) == 2150)
    }

    @Test func calorieEstimateDoesNotCutForLowWeight() {
        let result = CalorieEstimate.target(age: 25, heightCm: 170, weightKg: 50, activity: .az, goal: .ver)
        #expect(result?.kcal == 1550)
        #expect(result?.note != nil)
        // Saved as keeping weight, since that is what the number was worked out for.
        #expect(result?.goal == .koru)
    }

    @Test func theLowWeightNoteSurvivesTheFloor() throws {
        let result = try #require(CalorieEstimate.target(age: 70, heightCm: 150, weightKg: 38, activity: .az, goal: .ver))
        #expect(result.kcal == 1200)
        #expect(result.goal == .koru)
        let note = try #require(result.note)
        #expect(note.contains("kilo vermeyi önermiyoruz"))
        #expect(note.contains("1200"))
    }

    @Test func calorieEstimateNeverGoesBelowTheFloor() {
        let result = CalorieEstimate.target(age: 70, heightCm: 135, weightKg: 36, activity: .az, goal: .koru)
        #expect(result?.kcal == 1200)
    }

    @Test func calorieEstimateIsForAdultsInRange() {
        #expect(CalorieEstimate.target(age: 16, heightCm: 165, weightKg: 60, activity: .orta, goal: .koru) == nil)
        #expect(CalorieEstimate.target(age: 25, heightCm: 300, weightKg: 60, activity: .orta, goal: .koru) == nil)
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

struct ReminderTests {
    @Test func theReminderRepeatsDailyOnTheHour() throws {
        let trigger = try #require(Reminders.trigger(hour: 21))
        #expect(trigger.repeats)
        #expect(trigger.dateComponents.hour == 21)
        #expect(trigger.dateComponents.minute == 0)
        #expect(trigger.dateComponents.day == nil)
    }

    @Test func anHourOutsideTheDayIsRefused() {
        #expect(Reminders.trigger(hour: 24) == nil)
        #expect(Reminders.trigger(hour: -1) == nil)
    }
}

struct StepCounterTests {
    @Test func todayStartsAtLocalMidnight() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        let now = Date(timeIntervalSince1970: 1_796_570_000) // 6 Dec 2026, 17:33 in Istanbul
        let range = StepCounter.todayRange(now: now, calendar: calendar)
        #expect(range.end == now)
        #expect(calendar.component(.hour, from: range.start) == 0)
        #expect(calendar.isDate(range.start, inSameDayAs: now))
    }

    @Test func stepsAreGroupedTheTurkishWay() {
        #expect(StepCounter.format(8432) == "8.432")
        #expect(StepCounter.format(950) == "950")
    }

    @Test func theHealthCardSaysWhereTheConnectionStands() {
        #expect(StepCounter.statusLine(.unavailable, steps: nil) == "Bu cihazda Apple Sağlık yok.")
        #expect(StepCounter.statusLine(.notAsked, steps: nil).hasPrefix("Bağlı değil"))
        #expect(StepCounter.statusLine(.asked, steps: nil) == "Bağlı")
        #expect(StepCounter.statusLine(.asked, steps: 8432) == "Bağlı · bugün 8.432 adım")
    }

    @Test func theMealSheetOpensOnTheMealOfTheHour() {
        #expect(MealKind.likely(atHour: 8) == .kahvalti)
        #expect(MealKind.likely(atHour: 13) == .ogle)
        #expect(MealKind.likely(atHour: 16) == .ara)
        #expect(MealKind.likely(atHour: 20) == .aksam)
        #expect(MealKind.likely(atHour: 1) == .ara)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        let evening = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 19, minute: 30))!
        #expect(MealKind.likely(at: evening, calendar: calendar) == .aksam)
    }

    @Test func foodsFitForTheMealComeFirstAndNoneIsLost() {
        for kind in MealKind.allCases {
            let foods = Catalog.foods(for: kind)
            #expect(Set(foods) == Set(Catalog.foods))
            #expect(foods.count == Catalog.foods.count)
        }
        #expect(Catalog.foods(for: .kahvalti).first?.name == "Menemen")
        #expect(Catalog.foods(for: .aksam).first?.name == "Mercimek çorbası")
        #expect(Catalog.foods(for: .ara).first?.name == "Yoğurt")
    }

    @Test func aDebugBuildNeverReachesTheLiveProject() {
        #expect(FirebaseTarget.choose(isDebug: true, arguments: [], hasConfigFile: true) == .none)
        #expect(FirebaseTarget.choose(isDebug: true, arguments: ["-firebaseEmulators"], hasConfigFile: true) == .emulators)
        #expect(FirebaseTarget.choose(isDebug: false, arguments: [], hasConfigFile: true) == .live)
        #expect(FirebaseTarget.choose(isDebug: false, arguments: ["-firebaseEmulators"], hasConfigFile: false) == .none)
    }
}

@MainActor
struct HealthConsentTests {
    @Test func savedStateFromBeforeTheConsentStepLoadsWithoutConsent() throws {
        let old = #"{"nickname":"Ece","avatar":0,"goals":[],"areas":[],"habits":[],"pace":"dengeli","calorieTracking":false,"cycleTracking":false,"onboarded":true,"days":{}}"#
        let state = try JSONDecoder().decode(UserState.self, from: Data(old.utf8))
        #expect(state.healthConsent == nil)
    }

    @Test func someoneOnboardedWithoutConsentIsAskedOnceAndThenNotAgain() {
        let model = AppModel(remote: nil)
        #expect(!model.needsHealthConsent)
        model.state.onboarded = true
        #expect(model.needsHealthConsent)
        model.giveHealthConsent()
        #expect(model.state.healthConsent != nil)
        #expect(!model.needsHealthConsent)
    }
}
