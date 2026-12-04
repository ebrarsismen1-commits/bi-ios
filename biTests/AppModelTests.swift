import Foundation
import Testing
@testable import bi

private let istanbul = TimeZone(identifier: "Europe/Istanbul")!

/// 2026-11-30 at the given Istanbul hour (UTC+3).
private func at(hour: Int, minute: Int = 0) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = istanbul
    return calendar.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: hour, minute: minute))!
}

struct DayKeyTests {
    @Test func theKeyIsTheLocalDateNotTheUTCDate() {
        // 01:30 in Istanbul is still the 29th in UTC.
        #expect(DayKey.string(for: at(hour: 1, minute: 30), in: istanbul) == "2026-11-30")
        #expect(DayKey.string(for: at(hour: 1, minute: 30), in: TimeZone(identifier: "UTC")!) == "2026-11-29")
    }

    @Test func aWindowEndsTodayAndCrossesTheMonth() {
        let keys = DayKey.strings(endingAt: at(hour: 12), count: 3, in: istanbul)
        #expect(keys == ["2026-11-28", "2026-11-29", "2026-11-30"])
        #expect(DayKey.strings(endingAt: at(hour: 12).addingTimeInterval(86_400), count: 2, in: istanbul) == ["2026-11-30", "2026-12-01"])
    }

    @Test func theMorningIsOfferedUntilMidAfternoon() {
        #expect(DayPart.suggested(at: at(hour: 9), in: istanbul) == .morning)
        #expect(DayPart.suggested(at: at(hour: 15), in: istanbul) == .evening)
    }

    @Test func mealTypesFollowTheClock() {
        #expect(MealType.suggested(hour: 8) == .breakfast)
        #expect(MealType.suggested(hour: 12) == .lunch)
        #expect(MealType.suggested(hour: 19) == .dinner)
        #expect(MealType.suggested(hour: 23) == .snack)
    }
}

struct DayPatchTests {
    @Test func aFirstCheckInSetsScoresTheFlagAndStampsTheTime() {
        let patch = DayPatch.checkIn(.morning, energy: 6, mood: 7, stress: 3, alreadyCompleted: false)
        #expect(patch?.set == [
            "morning.energy": .int(6), "morning.mood": .int(7), "morning.stress": .int(3),
            "checkins.morningCompleted": .bool(true),
        ])
        #expect(patch?.stamp == ["morning.completedAt"])
    }

    @Test func editingACheckInNeverStampsTheTimeAgain() {
        let patch = DayPatch.checkIn(.evening, energy: 4, mood: 4, stress: 8, alreadyCompleted: true)
        #expect(patch?.stamp == [])
        #expect(patch?.set["checkins.eveningCompleted"] == .bool(true))
    }

    @Test func scoresOutsideOneToTenAreRefused() {
        #expect(DayPatch.checkIn(.morning, energy: 0, mood: 5, stress: 5, alreadyCompleted: false) == nil)
        #expect(DayPatch.checkIn(.morning, energy: 5, mood: 11, stress: 5, alreadyCompleted: false) == nil)
        #expect(DayPatch.sleep(minutes: 450, quality: 0) == nil)
        #expect(DayPatch.sleep(minutes: 0, quality: 5) == nil)
    }

    @Test func sleepReplacesOnlyTheSleepMap() {
        #expect(DayPatch.sleep(minutes: 450, quality: 8)?.set == ["sleep": .map(["durationMinutes": 450, "quality": 8])])
    }

    @Test func waterIsAddedOnTheServerAndStaysInRange() {
        #expect(DayPatch.water(currentMl: nil, deltaMl: 250)?.add == ["hydration.amountMl": 250])
        #expect(DayPatch.water(currentMl: 250, deltaMl: -250)?.add == ["hydration.amountMl": -250])
        #expect(DayPatch.water(currentMl: 0, deltaMl: -250) == nil)
        #expect(DayPatch.water(currentMl: 19_900, deltaMl: 250) == nil)
        #expect(DayPatch.water(currentMl: 500, deltaMl: 0) == nil)
    }
}

struct ModelParsingTests {
    @Test func theIslandIsLivelyForADayCalmForThreeAndThenRests() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let hoursAgo = { (hours: Double) in now.addingTimeInterval(-hours * 3600) }
        #expect(Vitality(lastActive: nil, now: now) == nil)
        #expect(Vitality(lastActive: hoursAgo(1), now: now) == .active)
        #expect(Vitality(lastActive: hoursAgo(24), now: now) == .calm)
        #expect(Vitality(lastActive: hoursAgo(71), now: now) == .calm)
        #expect(Vitality(lastActive: hoursAgo(72), now: now) == .dormant)
    }

    @Test func aDayReadsOnlyWhatWasRecorded() {
        let day = Day(data: [
            "date": "2026-11-30",
            "sleep": ["durationMinutes": 450, "quality": 8],
            "morning": ["energy": 6, "mood": 7, "stress": 3, "completedAt": Date()],
            "evening": ["energy": 4],
            "hydration": ["amountMl": 750],
        ])
        #expect(day?.sleepMinutes == 450)
        #expect(day?.morning == CheckIn(energy: 6, mood: 7, stress: 3, isCompleted: true))
        #expect(day?.evening == CheckIn(energy: 4))
        #expect(day?.waterMl == 750)
        #expect(day?.latestCheckIn?.energy == 6)
        #expect(Day(data: ["date": "2026-11-30"])?.waterMl == nil)
        #expect(Day(data: [:]) == nil)
    }

    @Test func aCatalogItemUsesItsEnabledVariantAndIsForSaleOnlyWhenActive() {
        var data: [String: Any] = [
            "itemId": "oak", "active": true, "priceCoins": 40, "ownershipMode": "stackable",
            "localization": ["en": ["name": "Oak"], "tr": ["name": "Meşe"]],
            "variants": [["variantId": "old", "enabled": false], ["variantId": "green", "enabled": true]],
        ]
        let item = AdaItem(data: data)
        #expect(item?.variantID == "green")
        #expect(item?.name(for: Locale(identifier: "tr")) == "Meşe")
        #expect(item?.name(for: Locale(identifier: "en")) == "Oak")
        data["active"] = false
        #expect(AdaItem(data: data)?.isForSale == false)
    }
}

struct TrendsTests {
    @Test func averagesSkipDaysWithoutAValueAndCompareWithTheDaysBefore() {
        let days = [
            Day(date: "2026-11-27", sleepMinutes: 360, waterMl: 1000),
            Day(date: "2026-11-29", sleepMinutes: 480, morning: CheckIn(energy: 4), evening: CheckIn(energy: 8)),
            Day(date: "2026-11-30", sleepMinutes: 420, waterMl: 0),
        ]
        let trends = Trends.compute(days: days, latest: ["2026-11-29", "2026-11-30"], previous: ["2026-11-27", "2026-11-28"])
        let sleep = trends.first { $0.metric == .sleep }
        #expect(sleep == Trend(metric: .sleep, value: 7.5, change: 1.5, loggedDays: 2))
        #expect(trends.first { $0.metric == .energy } == Trend(metric: .energy, value: 6, change: nil, loggedDays: 1))
        // Zero water is "not logged", and nothing to compare means no value at all.
        #expect(trends.first { $0.metric == .water } == Trend(metric: .water, value: nil, change: nil, loggedDays: 0))
        #expect(trends.first { $0.metric == .mood }?.value == nil)
    }
}

struct TodayModelTests {
    private func model(_ backend: FakeBackend, hour: Int = 9) -> TodayModel {
        let model = TodayModel(uid: "u", backend: backend, timeZone: istanbul, now: { at(hour: hour) })
        model.start()
        return model
    }

    @Test func aMorningCheckInSavesScoresAndSleepTogether() async {
        let backend = FakeBackend()
        let today = model(backend)
        #expect(today.date == "2026-11-30")
        #expect(today.suggestedPart == .morning)
        let saved = await today.saveCheckIn(.morning, energy: 6, mood: 7, stress: 3, sleep: (minutes: 450, quality: 8))
        #expect(saved)
        #expect(today.day?.morning == CheckIn(energy: 6, mood: 7, stress: 3, isCompleted: true))
        #expect(today.day?.sleepMinutes == 450)
        #expect(today.day?.evening == nil)
    }

    @Test func sleepIsSavedOnItsOwnWithoutACheckIn() async {
        let backend = FakeBackend()
        let today = model(backend)
        #expect(await today.saveSleep(minutes: 480, quality: 7))
        #expect(today.day?.sleepMinutes == 480)
        #expect(today.day?.sleepQuality == 7)
        #expect(today.day?.morning == nil)
        #expect(today.progress.done == 1)
        #expect(await !today.saveSleep(minutes: 0, quality: 7))
    }

    @Test func savingACheckInAgainKeepsItsFirstCompletionTime() async {
        let backend = FakeBackend()
        let today = model(backend)
        _ = await today.saveCheckIn(.evening, energy: 5, mood: 5, stress: 5)
        _ = await today.saveCheckIn(.evening, energy: 7, mood: 5, stress: 5)
        #expect(backend.completedStamps == ["evening.completedAt"])
        #expect(today.day?.evening?.energy == 7)
    }

    @Test func waterAddsUpAndCannotGoBelowZero() async {
        let backend = FakeBackend()
        let today = model(backend)
        await today.addWater(250)
        await today.addWater(250)
        await today.addWater(-250)
        #expect(today.day?.waterMl == 250)
        await today.addWater(-500)
        #expect(today.day?.waterMl == 250)
    }

    @Test func mealsAreAddedTrimmedAndCanBeDeleted() async {
        let backend = FakeBackend()
        let today = model(backend, hour: 12)
        #expect(today.suggestedMealType == .lunch)
        #expect(await today.addMeal(type: .lunch, description: "  lentil soup  "))
        #expect(await !today.addMeal(type: .lunch, description: "   "))
        #expect(today.meals.map(\.description) == ["lentil soup"])
        await today.delete(today.meals[0])
        #expect(today.meals.isEmpty)
    }

    @Test func aFailedSaveIsReported() async {
        let backend = FakeBackend()
        let today = model(backend)
        backend.fails = true
        #expect(await !today.saveCheckIn(.morning, energy: 5, mood: 5, stress: 5))
        #expect(today.saveFailed)
        #expect(today.day == nil)
    }
}

struct AccountModelTests {
    private let user = AuthUser(id: "u", email: "ada@example.com", isEmailVerified: true)

    @Test func aNewAccountGetsAProfileAndIsAskedForConsent() async {
        let backend = FakeBackend()
        let account = AccountModel(user: user, backend: backend)
        await account.load()
        #expect(backend.profiles["u"] != nil)
        #expect(account.gate == .needsConsent)
    }

    @Test func consentOpensTheAppAndWithdrawingClosesIt() async {
        let backend = FakeBackend()
        let account = AccountModel(user: user, backend: backend)
        await account.load()
        await account.giveConsent()
        #expect(account.gate == .needsOnboarding)
        #expect(backend.consents["u"] == Consent(healthData: true, aiTransfer: false))
        await account.withdrawConsent()
        #expect(account.gate == .needsConsent)
        #expect(backend.consents["u"]?.healthData == false)
    }

    @Test func anEarlierConsentOpensTheAppDirectly() async {
        let backend = FakeBackend()
        backend.consents["u"] = Consent(healthData: true, aiTransfer: true)
        backend.profiles["u"] = Profile(displayName: "Ada", interests: [.sleep], primaryGoal: .betterSleep, onboardingCompleted: true)
        let account = AccountModel(user: user, backend: backend)
        await account.load()
        #expect(account.gate == .ready)
    }

    @Test func theFirstQuestionsAreAskedOnceAfterConsent() async {
        let backend = FakeBackend()
        backend.consents["u"] = Consent(healthData: true, aiTransfer: false)
        let account = AccountModel(user: user, backend: backend)
        await account.load()
        #expect(account.gate == .needsOnboarding)

        var answers = OnboardingAnswers(name: "  Ada  ", interests: [.sleep, .nutrition], goal: .betterSleep)
        #expect(await account.completeOnboarding(answers))
        // The last page is still showing; the app opens when the person continues.
        #expect(account.gate == .needsOnboarding)
        account.enterApp()
        #expect(account.gate == .ready)
        #expect(backend.profiles["u"] == Profile(displayName: "Ada", interests: [.nutrition, .sleep], primaryGoal: .betterSleep, onboardingCompleted: true))

        answers.goal = nil
        #expect(await !AccountModel(user: user, backend: FakeBackend()).completeOnboarding(answers))
    }

    @Test func answersNeedANameAnInterestAndAGoal() {
        var answers = OnboardingAnswers()
        #expect(!answers.isComplete)
        answers.name = "   "
        answers.interests = [.movement]
        answers.goal = .moreEnergy
        #expect(!answers.isComplete)
        answers.name = String(repeating: "a", count: 80)
        #expect(answers.isComplete)
        #expect(answers.trimmedName.count == 50)
    }

    @Test func aFailedSaveKeepsTheQuestionsOpen() async {
        let backend = FakeBackend()
        backend.consents["u"] = Consent(healthData: true, aiTransfer: false)
        let account = AccountModel(user: user, backend: backend)
        await account.load()
        backend.fails = true
        #expect(await !account.completeOnboarding(OnboardingAnswers(name: "Ada", interests: [.sleep], goal: .betterSleep)))
        #expect(account.saveFailed)
        account.enterApp()
        #expect(account.gate == .needsOnboarding)
    }

    @Test func aProfileReadsTheBackendsFieldNames() {
        let profile = Profile(data: [
            "displayName": "Ada",
            "preferences": ["interests": ["sleep", "mental_wellbeing", "unknown"], "primaryGoal": "manage_stress"],
            "onboarding": ["completed": true],
        ])
        #expect(profile == Profile(displayName: "Ada", interests: [.sleep, .mentalWellbeing], primaryGoal: .manageStress, onboardingCompleted: true))
        #expect(Profile(data: ["onboarding": ["completed": false]]) == Profile())
    }

    @Test func anUnreachableServerAsksToTryAgain() async {
        let backend = FakeBackend()
        backend.fails = true
        let account = AccountModel(user: user, backend: backend)
        await account.load()
        #expect(account.gate == .failed)
    }

    @Test func theNameIsTrimmedAndSaved() async {
        let backend = FakeBackend()
        let account = AccountModel(user: user, backend: backend)
        await account.load()
        await account.saveName("  Ada  ")
        #expect(backend.profiles["u"]?.displayName == "Ada")
        #expect(account.profile.displayName == "Ada")
    }

    @Test func deletingReportsWhetherTheServerDidIt() async {
        let backend = FakeBackend()
        let account = AccountModel(user: user, backend: backend)
        #expect(await account.deleteAccount())
        #expect(backend.deletedAccount)
        backend.fails = true
        #expect(await !account.deleteAccount())
        #expect(account.deleteFailed)
    }
}

struct InsightsAndAdaModelTests {
    @Test func insightsCoverTwoWeeksEndingToday() async {
        let backend = FakeBackend()
        backend.days["2026-11-30"] = Day(date: "2026-11-30", sleepMinutes: 480)
        backend.days["2026-11-20"] = Day(date: "2026-11-20", sleepMinutes: 420)
        backend.days["2026-11-10"] = Day(date: "2026-11-10", sleepMinutes: 60)
        backend.suggestionList = [.water]
        let insights = InsightsModel(uid: "u", backend: backend, timeZone: istanbul, now: { at(hour: 12) })
        await insights.load()
        #expect(insights.phase == .ready)
        #expect(insights.trends.first { $0.metric == .sleep } == Trend(metric: .sleep, value: 8, change: 1, loggedDays: 1))
        #expect(insights.suggestions == [.water])
    }

    @Test func buyingSpendsCoinsAndAUniqueItemIsBoughtOnce() async {
        let bench = AdaItem(id: "bench", nameEnglish: "Bench", nameTurkish: "Bank", price: 30, variantID: "v", isUnique: true)
        let backend = FakeBackend()
        backend.islandState = Island(coins: 100, vitality: .active)
        backend.shopItems = [bench]
        let ada = AdaModel(uid: "u", backend: backend)
        await ada.load()
        #expect(ada.phase == .ready)
        await ada.buy(bench)
        await ada.buy(bench)
        #expect(ada.island.coins == 70)
        #expect(ada.owned.map(\.count) == [1])
    }

    @Test func anItemThatCostsTooMuchIsNotBought() async {
        let tree = AdaItem(id: "tree", nameEnglish: "Tree", nameTurkish: "Ağaç", price: 30, variantID: "v", isUnique: false)
        let backend = FakeBackend()
        backend.islandState = Island(coins: 10)
        backend.shopItems = [tree]
        let ada = AdaModel(uid: "u", backend: backend)
        await ada.load()
        await ada.buy(tree)
        #expect(ada.island.coins == 10)
        #expect(ada.owned.isEmpty)
    }

    @Test func aRetryAfterALostAnswerDoesNotBuyTwice() async {
        let backend = FakeBackend()
        let bench = AdaItem(id: "bench", nameEnglish: "Bench", nameTurkish: "Bank", price: 160, variantID: "v", isUnique: false)
        backend.islandState = Island(coins: 400)
        backend.shopItems = [bench]
        let ada = AdaModel(uid: "u", backend: backend)
        await ada.load()

        backend.losesPurchaseAnswer = true
        await ada.buy(bench)
        #expect(ada.buyFailed)
        backend.losesPurchaseAnswer = false
        await ada.buy(bench)
        // Asked twice with one id: paid once, owned once.
        #expect(backend.purchaseRequestIDs.count == 1)
        #expect(ada.island.coins == 240)
        #expect(ada.island.count(of: bench) == 1)
    }

    @Test func adaOpensAndReadsTheCatalogOnce() async {
        let backend = FakeBackend()
        let ada = AdaModel(uid: "u", backend: backend)
        await ada.load()
        await ada.load()
        #expect(backend.adaOpens == 1)
        #expect(backend.catalogReads == 1)
    }
}

struct LaunchTests {
    @Test func theProfileIsReadOnceAtLaunch() async {
        let backend = FakeBackend()
        let account = AccountModel(user: AuthUser(id: "u", email: "ada@example.com", isEmailVerified: true), backend: backend)
        await account.load()
        #expect(backend.profileReads == 1)
    }
}

struct IslandLayoutTests {
    private func item(_ id: String, price: Int, unique: Bool = false) -> AdaItem {
        AdaItem(id: id, nameEnglish: id, nameTurkish: id, price: price, variantID: "default", isUnique: unique)
    }

    @Test func anEmptyIslandHasNoPieces() {
        #expect(IslandLayout.placements(owned: []).isEmpty)
    }

    @Test func buildingsTakeTheCentralSpotsAndAreTheLargest() {
        let placements = IslandLayout.placements(owned: [(item("path", price: 60), 2), (item("spa", price: 1200, unique: true), 1)])
        #expect(placements.count == 3)
        let spa = placements.first { $0.itemID == "spa" }
        #expect(spa?.id == 0)
        #expect(spa?.width == 0.24)
        #expect(placements.filter { $0.itemID == "path" }.map(\.id).sorted() == [1, 2])
    }

    @Test func piecesAreDrawnBackToFrontAndStopWhenTheSpotsRunOut() {
        let placements = IslandLayout.placements(owned: [(item("grass", price: 65), 50)])
        #expect(placements.count == IslandLayout.spots.count)
        #expect(placements.map(\.y) == placements.map(\.y).sorted())
        #expect(Set(placements.map(\.id)).count == placements.count)
    }

    @Test func theSamePiecesAlwaysLandOnTheSameSpots() {
        let owned = [(item("b", price: 100), 1), (item("a", price: 100), 1), (item("tree", price: 220), 1)]
        #expect(IslandLayout.placements(owned: owned) == IslandLayout.placements(owned: owned.reversed()))
        #expect(IslandLayout.placements(owned: owned).first { $0.itemID == "tree" }?.id == 0)
    }
}
