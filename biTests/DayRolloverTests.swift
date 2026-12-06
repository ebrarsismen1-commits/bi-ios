import Foundation
import Testing
@testable import bi

@MainActor
struct DayRolloverTests {
    /// Records what the model asks of the archipelago.
    final class FakeCircles: CircleBackend {
        var days: [String] = []
        func observe(today: String, onChange: @escaping (Archipelago?) -> Void) { days.append(today) }
        func changeDay(_ today: String) { days.append(today) }
        func publish(_ card: ProfileCard) async throws {}
        func create(name: String) async throws {}
        func join(code: String) async throws {}
        func leave() async throws {}
        func send(_ kind: InteractionKind, to neighbor: String) async throws {}
        func removeEverything() async throws {}
    }

    @Test func aNewDayStartsEmpty() {
        let model = AppModel(remote: nil)
        model.rollOver(to: "2030-01-01")
        model.setWater(3)
        #expect(model.today.water == 3)

        #expect(model.rollOver(to: "2030-01-02"))
        #expect(model.todayKey == "2030-01-02")
        #expect(model.today.water == 0)
        // Yesterday is kept.
        #expect(model.state.log(on: "2030-01-01").water == 3)
    }

    @Test func theSameDayChangesNothing() {
        let model = AppModel(remote: nil)
        model.rollOver(to: "2030-01-01")
        #expect(!model.rollOver(to: "2030-01-01"))
    }

    @Test func theArchipelagoMovesToTheNewDay() {
        let circles = FakeCircles()
        let model = AppModel(remote: nil, circles: circles)
        model.circle.start(today: "2030-01-01")
        model.rollOver(to: "2030-01-02")
        #expect(circles.days == ["2030-01-01", "2030-01-02"])
    }
}

@MainActor
struct SavingTests {
    @Test func theNewerCopyWins() {
        var old = UserState()
        old.nickname = "eski"
        old.modified = Date(timeIntervalSince1970: 100)
        var new = UserState()
        new.nickname = "yeni"
        new.modified = Date(timeIntervalSince1970: 200)
        #expect(AppModel.newer(local: new, remote: old)?.nickname == "yeni")
        #expect(AppModel.newer(local: old, remote: new)?.nickname == "yeni")
        // Without dates, as saved by older versions, the server copy wins as before.
        #expect(AppModel.newer(local: UserState(), remote: new)?.nickname == "yeni")
        #expect(AppModel.newer(local: new, remote: nil)?.nickname == "yeni")
        #expect(AppModel.newer(local: nil, remote: nil) == nil)
    }

    @Test func aChangeIsStamped() {
        let model = AppModel(remote: nil)
        model.setWater(2)
        #expect(model.state.modified != nil)
    }

    @Test func aCardNeverCountsMoreDoneThanItsTotal() {
        var state = UserState()
        state.habits = (0..<60).map { Habit(id: "h\($0)", title: "h", area: .bakim) }
        state.days["2030-01-01"] = DayLog(done: state.habits.map(\.id))
        let card = ProfileCard(state: state, today: "2030-01-01")
        #expect(card.total == 50)
        #expect(card.done == 50)
    }

    @Test func habitsStopAtFiftyAndCanBeRemoved() {
        let model = AppModel(remote: nil)
        for index in 0..<55 { model.addHabit(title: "h\(index)") }
        #expect(model.state.habits.count == AppModel.maxHabits)
        let first = model.state.habits[0]
        model.removeHabit(first)
        #expect(!model.state.habits.contains(first))
    }
}
