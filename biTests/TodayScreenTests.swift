import Foundation
import Testing
@testable import bi

private let istanbul = TimeZone(identifier: "Europe/Istanbul")!

/// 2026-11-30 (a Monday) at the given Istanbul hour (UTC+3), or another day of that month.
private func at(hour: Int, day: Int = 30) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = istanbul
    return calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour))!
}

struct GreetingTests {
    @Test func theGreetingFollowsTheClock() {
        #expect(Greeting.at(hour: 4) == .evening)
        #expect(Greeting.at(hour: 5) == .morning)
        #expect(Greeting.at(hour: 11) == .morning)
        #expect(Greeting.at(hour: 12) == .afternoon)
        #expect(Greeting.at(hour: 16) == .afternoon)
        #expect(Greeting.at(hour: 17) == .evening)
        #expect(Greeting.at(hour: 23) == .evening)
    }

    @Test func theHourIsThePersonsOwnNotUTC() {
        // 01:00 in Istanbul is still 22:00 the day before in UTC; both are evening, 06:00 is 03:00 UTC.
        #expect(Greeting.at(at(hour: 6), in: istanbul) == .morning)
        #expect(Greeting.at(at(hour: 6), in: TimeZone(identifier: "UTC")!) == .evening)
    }
}

struct WeekStripTests {
    @Test func aWeekStartingOnMondayHoldsToday() {
        let days = WeekStrip.days(around: at(hour: 9), in: istanbul, firstWeekday: 2)
        #expect(days.map(\.id) == ["2026-11-30", "2026-12-01", "2026-12-02", "2026-12-03", "2026-12-04", "2026-12-05", "2026-12-06"])
        #expect(days.map(\.isToday) == [true, false, false, false, false, false, false])
    }

    @Test func aWeekStartingOnSundayPutsMondaySecond() {
        let days = WeekStrip.days(around: at(hour: 9), in: istanbul, firstWeekday: 1)
        #expect(days.first?.id == "2026-11-29")
        #expect(days.last?.id == "2026-12-05")
        #expect(days.firstIndex { $0.isToday } == 1)
    }

    @Test func theLastDayOfTheWeekStaysInItsOwnWeek() {
        // Sunday 29 November closes the week that began on Monday the 23rd.
        let days = WeekStrip.days(around: at(hour: 23, day: 29), in: istanbul, firstWeekday: 2)
        #expect(days.first?.id == "2026-11-23")
        #expect(days.last?.id == "2026-11-29")
        #expect(days.last?.isToday == true)
        #expect(days.filter(\.isToday).count == 1)
    }
}

struct WaterAmountTests {
    @Test func aCustomAmountIsWholeMillilitresInRange() {
        #expect(WaterAmount.parse("330") == 330)
        #expect(WaterAmount.parse(" 10 ") == 10)
        #expect(WaterAmount.parse("3000") == 3000)
        #expect(WaterAmount.parse("9") == nil)
        #expect(WaterAmount.parse("3001") == nil)
        #expect(WaterAmount.parse("") == nil)
        #expect(WaterAmount.parse("-250") == nil)
        #expect(WaterAmount.parse("2.5") == nil)
        #expect(WaterAmount.parse("two") == nil)
        #expect(WaterAmount.parse("٢٥٠") == nil)
    }
}

struct SleepLengthTests {
    @Test func sleepMovesInHalfHoursAndStaysInRange() {
        #expect(SleepLength.moved(450, by: 1) == 480)
        #expect(SleepLength.moved(450, by: -1) == 420)
        #expect(SleepLength.moved(30, by: -1) == 30)
        #expect(SleepLength.moved(960, by: 1) == 960)
        // A length saved elsewhere that is not a half hour snaps first.
        #expect(SleepLength.moved(437, by: 1) == 480)
    }

    @Test func everyLengthThatCanBeChosenCanBeSaved() {
        #expect(DayPatch.sleep(minutes: SleepLength.range.lowerBound, quality: 5) != nil)
        #expect(DayPatch.sleep(minutes: SleepLength.range.upperBound, quality: 5) != nil)
    }
}

struct TodayScreenModelTests {
    private func model(_ backend: FakeBackend, hour: Int = 9) -> TodayModel {
        let model = TodayModel(uid: "u", backend: backend, timeZone: istanbul, now: { at(hour: hour) })
        model.start()
        return model
    }

    @Test func theDayCountsAsLoadedOnceItArrivesEvenWhenEmpty() {
        let backend = FakeBackend()
        let waiting = TodayModel(uid: "u", backend: backend, timeZone: istanbul, now: { at(hour: 9) })
        #expect(!waiting.isLoaded)
        waiting.start()
        #expect(waiting.isLoaded)
        #expect(waiting.day == nil)
    }

    @Test func theModelGreetsAndShowsItsWeek() {
        let today = model(FakeBackend(), hour: 18)
        #expect(today.greeting == .evening)
        #expect(today.week(firstWeekday: 2).first { $0.isToday }?.id == "2026-11-30")
    }

    @Test func undoTakesBackTheLastAmountAdded() async {
        let today = model(FakeBackend())
        #expect(today.undoWaterMl == nil)
        #expect(await !today.undoWater())
        await today.addWater(250)
        await today.addWater(500)
        #expect(today.waterLog == [250, 500])
        #expect(today.undoWaterMl == 500)
        #expect(await today.undoWater())
        #expect(today.waterMl == 250)
        #expect(today.undoWaterMl == 250)
        #expect(await today.undoWater())
        #expect(today.waterMl == 0)
        #expect(today.undoWaterMl == nil)
    }

    @Test func withNothingRememberedUndoTakesBackOneGlassAtMost() async {
        let backend = FakeBackend()
        backend.days["2026-11-30"] = Day(date: "2026-11-30", waterMl: 600)
        let today = model(backend)
        #expect(today.undoWaterMl == 250)
        await today.undoWater()
        await today.undoWater()
        #expect(today.waterMl == 100)
        #expect(today.undoWaterMl == 100)
        await today.undoWater()
        #expect(today.waterMl == 0)
    }

    @Test func waterStopsAtTheDailyLimit() async {
        let backend = FakeBackend()
        backend.days["2026-11-30"] = Day(date: "2026-11-30", waterMl: DayPatch.maxDailyWaterMl - 300)
        let today = model(backend)
        #expect(today.canAddWater(250))
        #expect(!today.canAddWater(500))
        #expect(!today.canAddWater(0))
        #expect(await !today.addWater(500))
        #expect(today.waterLog.isEmpty)
    }

    @Test func aFailedWaterSaveIsReportedAndNotRemembered() async {
        let backend = FakeBackend()
        let today = model(backend)
        backend.fails = true
        #expect(await !today.addWater(250))
        #expect(today.saveFailed)
        #expect(today.waterLog.isEmpty)
    }
}

struct DayProgressTests {
    @Test func eachKindOfRecordCountsOnce() {
        #expect(DayProgress(day: nil, mealCount: 0).done == 0)
        let morning = Day(date: "2026-11-30", morning: CheckIn(energy: 5, mood: 5, stress: 5, isCompleted: true))
        #expect(DayProgress(day: morning, mealCount: 0).done == 1)
        let both = Day(date: "2026-11-30", morning: morning.morning, evening: morning.morning)
        #expect(DayProgress(day: both, mealCount: 3).done == 2)
    }

    @Test func anUnfinishedCheckInAndEmptyWaterDoNotCount() {
        let day = Day(date: "2026-11-30", morning: CheckIn(energy: 5), waterMl: 0)
        #expect(DayProgress(day: day, mealCount: 0).done == 0)
    }

    @Test func theDayIsCompleteWithAllFour() {
        let day = Day(
            date: "2026-11-30", sleepMinutes: 450, sleepQuality: 7,
            evening: CheckIn(energy: 5, mood: 5, stress: 5, isCompleted: true), waterMl: 250
        )
        let progress = DayProgress(day: day, mealCount: 1)
        #expect(progress.isComplete)
        #expect(progress.fraction == 1)
        #expect(DayProgress(day: day, mealCount: 0).fraction == 0.75)
    }
}
