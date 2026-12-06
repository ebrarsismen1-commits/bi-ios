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
