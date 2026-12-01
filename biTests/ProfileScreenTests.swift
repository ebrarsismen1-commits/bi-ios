import Foundation
import Testing
@testable import bi

struct ProfileRulesTests {
    private let english = Locale(identifier: "en")

    @Test func initialsComeFromTheFirstTwoWords() {
        #expect(ProfileRules.initials(of: "Ada", locale: english) == "A")
        #expect(ProfileRules.initials(of: "ada lovelace", locale: english) == "AL")
        #expect(ProfileRules.initials(of: "  Ada   Augusta  Lovelace ", locale: english) == "AA")
    }

    @Test func thereAreNoInitialsWithoutAName() {
        #expect(ProfileRules.initials(of: nil, locale: english) == "")
        #expect(ProfileRules.initials(of: "   ", locale: english) == "")
    }

    @Test func initialsFollowTheLanguagesCapitals() {
        #expect(ProfileRules.initials(of: "ilkay ışık", locale: Locale(identifier: "tr")) == "İI")
        #expect(ProfileRules.initials(of: "ilkay", locale: english) == "I")
    }

    @Test func aNameIsTrimmedAndCutAtFiftyCharacters() {
        #expect(ProfileRules.name("  Ada  ") == "Ada")
        #expect(ProfileRules.name(" \n ") == nil)
        #expect(ProfileRules.name("") == nil)
        #expect(ProfileRules.name(String(repeating: "a", count: 80))?.count == 50)
        // A cut that lands on a space does not leave it at the end.
        #expect(ProfileRules.name(String(repeating: "a", count: 49) + " b") == String(repeating: "a", count: 49))
    }

    @Test func preferencesNeedAnInterestAndAGoal() {
        var draft = PreferencesDraft()
        #expect(!draft.isValid)
        draft.goal = .moreEnergy
        #expect(!draft.isValid)
        draft.toggle(.sleep)
        #expect(draft.isValid)
        draft.toggle(.sleep)
        #expect(!draft.isValid)
        #expect(!PreferencesDraft(interests: [.sleep], goal: nil).isValid)
    }

    @Test func interestsAreSavedInTheBackendsOrderWithoutRepeats() {
        var draft = PreferencesDraft(profile: Profile(interests: [.sleep, .sleep, .routine], primaryGoal: .betterSleep))
        draft.toggle(.nutrition)
        #expect(draft.orderedInterests == [.nutrition, .sleep, .routine])
        #expect(draft.goal == .betterSleep)
    }
}

struct ProfileEditingTests {
    private let user = AuthUser(id: "u", email: "ada@example.com", isEmailVerified: true)

    private func readyAccount(_ backend: FakeBackend) async -> AccountModel {
        backend.consents["u"] = Consent(healthData: true, aiTransfer: false)
        backend.profiles["u"] = Profile(displayName: "Ada", interests: [.sleep], primaryGoal: .betterSleep, onboardingCompleted: true)
        let account = AccountModel(user: user, backend: backend)
        await account.load()
        return account
    }

    @Test func preferencesAreSavedAndShown() async {
        let backend = FakeBackend()
        let account = await readyAccount(backend)
        #expect(await account.savePreferences(PreferencesDraft(interests: [.movement, .nutrition], goal: .moreEnergy)))
        let expected = Profile(displayName: "Ada", interests: [.nutrition, .movement], primaryGoal: .moreEnergy, onboardingCompleted: true)
        #expect(account.profile == expected)
        #expect(backend.profiles["u"] == expected)
        #expect(!account.saveFailed)
        #expect(account.gate == .ready)
    }

    @Test func preferencesWithoutAnInterestOrAGoalNeverReachTheServer() async {
        let backend = FakeBackend()
        let account = await readyAccount(backend)
        #expect(await !account.savePreferences(PreferencesDraft(interests: [], goal: .moreEnergy)))
        #expect(await !account.savePreferences(PreferencesDraft(interests: [.movement], goal: nil)))
        #expect(backend.profiles["u"]?.interests == [.sleep])
        #expect(backend.profiles["u"]?.primaryGoal == .betterSleep)
        #expect(account.profile.interests == [.sleep])
    }

    @Test func aFailedPreferencesSaveKeepsTheOldChoicesAndSaysSo() async {
        let backend = FakeBackend()
        let account = await readyAccount(backend)
        backend.fails = true
        #expect(await !account.savePreferences(PreferencesDraft(interests: [.movement], goal: .moreEnergy)))
        #expect(account.saveFailed)
        #expect(account.profile.interests == [.sleep])
        #expect(account.profile.primaryGoal == .betterSleep)
        #expect(!account.isBusy)
    }

    @Test func unchangedPreferencesSucceedWithoutAWrite() async {
        let backend = FakeBackend()
        let account = await readyAccount(backend)
        backend.fails = true
        #expect(await account.savePreferences(PreferencesDraft(interests: [.sleep], goal: .betterSleep)))
        #expect(!account.saveFailed)
    }

    @Test func savingANameReportsWhetherItWorked() async {
        let backend = FakeBackend()
        let account = await readyAccount(backend)
        #expect(await account.saveName("  Grace  "))
        #expect(backend.profiles["u"]?.displayName == "Grace")
        #expect(await account.saveName("Grace"))
        #expect(await !account.saveName("   "))
        #expect(account.profile.displayName == "Grace")
        backend.fails = true
        #expect(await !account.saveName("Ada"))
        #expect(account.saveFailed)
        #expect(account.profile.displayName == "Grace")
    }
}
