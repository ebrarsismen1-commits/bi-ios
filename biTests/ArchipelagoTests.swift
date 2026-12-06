import Foundation
import Testing
@testable import bi

@MainActor
struct ArchipelagoTests {
    private let today = "2026-12-06"

    private func card(done: Int, day: String) -> ProfileCard {
        ProfileCard(nickname: "nar", level: 3, streak: 5, drops: 40, done: done, total: 3, day: day)
    }

    @Test func theCardSharesCountsOnly() {
        var state = UserState()
        state.nickname = "ada"
        state.habits = Array(Catalog.habits.prefix(3))
        state.days[today] = DayLog(done: [state.habits[0].id, "removed-habit"])
        let card = ProfileCard(state: state, today: today)
        #expect(card == ProfileCard(nickname: "ada", level: 1, streak: 1, drops: 2, done: 1, total: 3, day: today))
    }

    @Test func levelsGoUpEvery25Drops() {
        #expect(ProfileCard.level(drops: 0) == 1)
        #expect(ProfileCard.level(drops: 24) == 1)
        #expect(ProfileCard.level(drops: 25) == 2)
        #expect(ProfileCard.level(drops: 140) == 6)
    }

    @Test func yesterdaysCardCountsAsNothingDoneToday() {
        let stale = Neighbor(id: "n", card: card(done: 2, day: "2026-12-05"), receivedDrops: 3, today: today)
        #expect(stale.done == 0)
        #expect(stale.streak == 0)
        #expect(stale.drops == 43)
        let fresh = Neighbor(id: "n", card: card(done: 2, day: today), receivedDrops: 0, today: today)
        #expect(fresh.done == 2)
    }

    @Test func activeCountIncludesThePerson() {
        let archipelago = Archipelago(
            id: "c", name: "Sabah Koyu", code: "ABC234",
            neighbors: [Neighbor(id: "a", card: card(done: 1, day: today), receivedDrops: 0, today: today),
                        Neighbor(id: "b", card: card(done: 0, day: today), receivedDrops: 0, today: today)],
            sent: ["b": [.nudge]], received: [:])
        #expect(archipelago.memberCount == 3)
        #expect(archipelago.activeCount(selfDoneToday: 0) == 1)
        #expect(archipelago.activeCount(selfDoneToday: 2) == 2)
        #expect(archipelago.hasSent(.nudge, to: "b"))
        #expect(!archipelago.hasSent(.drop, to: "b"))
        #expect(archipelago.invitation.contains("ABC234"))
    }

    @Test func aBuildWithoutFirebaseSaysTheArchipelagoIsUnavailable() {
        #expect(CircleModel(backend: nil).status == .unavailable)
    }
}
