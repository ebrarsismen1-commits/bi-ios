import Foundation
import Testing
@testable import bi

struct TodayRolloverTests {
    private let utc = TimeZone(identifier: "UTC")!

    private func date(day: Int, hour: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    @Test func whatIsLoggedAfterMidnightGoesToTheNewDay() async {
        let backend = FakeBackend()
        var now = date(day: 1, hour: 23)
        let today = TodayModel(uid: "u", backend: backend, timeZone: utc, now: { now })
        today.start()
        _ = await today.addWater(250)
        #expect(backend.days["2026-12-01"]?.waterMl == 250)

        // The app stays open; nothing calls start() again.
        now = date(day: 2, hour: 1)
        _ = await today.addWater(500)
        #expect(today.date == "2026-12-02")
        #expect(backend.days["2026-12-01"]?.waterMl == 250)
        #expect(backend.days["2026-12-02"]?.waterMl == 500)
        #expect(today.day?.waterMl == 500)
    }
}
