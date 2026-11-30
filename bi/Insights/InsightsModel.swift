import Foundation
import Observation

/// The last week against the week before, plus the server's suggestions.
@Observable
final class InsightsModel {
    static let window = 7

    enum Phase: Equatable {
        case loading
        case ready
        case failed
    }

    private let uid: String
    private let backend: Backend
    private let timeZone: TimeZone
    private let now: () -> Date

    private(set) var phase: Phase = .loading
    private(set) var trends: [Trend] = []
    private(set) var suggestions: [Suggestion] = []

    init(uid: String, backend: Backend, timeZone: TimeZone = .current, now: @escaping () -> Date = Date.init) {
        self.uid = uid
        self.backend = backend
        self.timeZone = timeZone
        self.now = now
    }

    func load() async {
        let keys = DayKey.strings(endingAt: now(), count: Self.window * 2, in: timeZone)
        guard let first = keys.first, let last = keys.last else { return }
        do {
            let days = try await backend.days(uid: uid, from: first, through: last)
            trends = Trends.compute(days: days, latest: Array(keys.suffix(Self.window)), previous: Array(keys.prefix(Self.window)))
            // Suggestions appear once the server has seen enough days; until then there are none.
            suggestions = (try? await backend.suggestions(uid: uid)) ?? []
            phase = .ready
        } catch {
            phase = .failed
        }
    }
}
