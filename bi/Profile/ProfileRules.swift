import Foundation

/// What the backend accepts for a profile, checked before anything is sent.
nonisolated enum ProfileRules {
    static let maxNameLength = OnboardingAnswers.maxNameLength

    /// The name as it is saved: trimmed and at most 50 characters. nil when nothing is left.
    static func name(_ raw: String) -> String? {
        let name = String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxNameLength))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }

    /// Up to two initials for the avatar, from the first two words. Empty when there is no name.
    static func initials(of name: String?, locale: Locale = .current) -> String {
        (name ?? "")
            .split(whereSeparator: \.isWhitespace)
            .prefix(2)
            .compactMap(\.first)
            .map { String($0).uppercased(with: locale) }
            .joined()
    }
}

/// Interests and the one goal while they are being edited in the You tab.
nonisolated struct PreferencesDraft: Equatable, Sendable {
    var interests: Set<Interest> = []
    var goal: PrimaryGoal?

    init(interests: Set<Interest> = [], goal: PrimaryGoal? = nil) {
        self.interests = interests
        self.goal = goal
    }

    init(profile: Profile) {
        self.init(interests: Set(profile.interests), goal: profile.primaryGoal)
    }

    /// Adds the interest, or takes it back when it was already chosen.
    mutating func toggle(_ interest: Interest) {
        if interests.remove(interest) == nil { interests.insert(interest) }
    }

    /// In the backend's order and without repeats, so the saved list is the same however they were tapped.
    var orderedInterests: [Interest] { Interest.allCases.filter(interests.contains) }

    /// After onboarding there is always at least one interest and a goal.
    var isValid: Bool { !interests.isEmpty && goal != nil }
}
