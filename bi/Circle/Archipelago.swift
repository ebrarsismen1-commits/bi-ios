import Foundation

/// What neighbors see of a person: a nickname and counts. Never which habits, notes or moods.
nonisolated struct ProfileCard: Equatable, Sendable {
    var nickname: String
    var level: Int
    var streak: Int
    var drops: Int
    var done: Int
    var total: Int
    /// The day `done` belongs to, so yesterday's count is not shown as today's.
    var day: String

    init(nickname: String, level: Int, streak: Int, drops: Int, done: Int, total: Int, day: String) {
        self.nickname = nickname
        self.level = level
        self.streak = streak
        self.drops = drops
        self.done = done
        self.total = total
        self.day = day
    }

    init(state: UserState, today: String) {
        let done = Set(state.log(on: today).done).intersection(state.habits.map(\.id)).count
        // The server refuses a card whose done is above its total, and a total above 50.
        let total = min(state.habits.count, 50)
        self.init(nickname: String(state.nickname.prefix(24)),
                  level: Self.level(drops: state.drops),
                  streak: state.streak(today: today),
                  drops: state.drops,
                  done: min(done, total),
                  total: total,
                  day: today)
    }

    /// One level for every 25 drops, starting at 1.
    static func level(drops: Int) -> Int { min(1 + max(drops, 0) / 25, 1000) }
}

/// A neighbor's island as the archipelago shows it.
nonisolated struct Neighbor: Identifiable, Hashable, Sendable {
    let id: String
    let nickname: String
    let level: Int
    let streak: Int
    let drops: Int
    let done: Int
    let total: Int

    /// A card from an earlier day counts as nothing done today. Drops left by neighbors are
    /// added to the person's own.
    init(id: String, card: ProfileCard, receivedDrops: Int, today: String) {
        self.id = id
        nickname = card.nickname
        level = card.level
        streak = card.day == today ? card.streak : 0
        drops = card.drops + receivedDrops
        done = card.day == today ? card.done : 0
        total = card.total
    }
}

nonisolated enum InteractionKind: String, CaseIterable, Sendable {
    case nudge, drop, applause
}

/// The archipelago the person belongs to, as one value the screen can draw.
nonisolated struct Archipelago: Equatable, Sendable {
    var id: String
    var name: String
    var code: String
    var neighbors: [Neighbor]
    /// What the person already sent today, by neighbor.
    var sent: [String: Set<InteractionKind>]
    /// What neighbors sent the person today.
    var received: [InteractionKind: Int]

    var memberCount: Int { neighbors.count + 1 }

    func activeCount(selfDoneToday: Int) -> Int {
        neighbors.filter { $0.done > 0 }.count + (selfDoneToday > 0 ? 1 : 0)
    }

    func hasSent(_ kind: InteractionKind, to neighbor: String) -> Bool {
        sent[neighbor]?.contains(kind) ?? false
    }

    /// The text the invite share sheet sends.
    var invitation: String {
        "bi' ile adamı büyütüyorum. \(name) takımadama katıl: uygulamada Takımada > Davet koduyla katıl, kod \(code)"
    }
}
