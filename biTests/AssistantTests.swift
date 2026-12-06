import Foundation
import Testing
import UIKit
@testable import bi

/// Answers from a script and remembers what it was asked.
private final class FakeAssistant: Assistant, @unchecked Sendable {
    var answers: [Result<String, AssistantError>]
    private(set) var asked: [[ChatTurn]] = []

    init(_ answers: [Result<String, AssistantError>]) {
        self.answers = answers
    }

    func estimateMeal(text: String?, jpeg: Data?) async throws -> MealEstimate {
        MealEstimate(isFood: true, items: [], note: "")
    }

    func reply(to turns: [ChatTurn]) async throws -> String {
        asked.append(turns)
        return try answers.removeFirst().get()
    }
}

@MainActor
struct AssistantTests {
    @Test func aMessageGetsAnAnswer() async {
        let fake = FakeAssistant([.success("Akşam ekranı biraz erken kapatmayı deneyebilirsin.")])
        let chat = ChatModel(assistant: fake)
        #expect(await chat.send("  Uyuyamıyorum  "))
        #expect(chat.turns.map(\.role) == [.user, .model])
        #expect(chat.turns[0].text == "Uyuyamıyorum")
        #expect(chat.error == nil)
        #expect(!chat.isSending)
    }

    @Test func emptyOrTooLongMessagesAreNotSent() async {
        let chat = ChatModel(assistant: FakeAssistant([]))
        #expect(await chat.send("   ") == false)
        #expect(await chat.send(String(repeating: "a", count: ChatModel.maxLength + 1)) == false)
        #expect(chat.turns.isEmpty)
    }

    @Test func aFailedMessageCanBeSentAgain() async {
        let fake = FakeAssistant([.failure(.busy), .success("Buradayım.")])
        let chat = ChatModel(assistant: fake)
        await chat.send("Merhaba")
        #expect(chat.error == .busy)
        #expect(chat.turns.count == 1)
        await chat.retry()
        #expect(chat.error == nil)
        #expect(chat.turns.map(\.text) == ["Merhaba", "Buradayım."])
        // The retry sent the message once, not twice.
        #expect(fake.asked.last?.count == 1)
    }

    @Test func onlyTheEndOfALongConversationIsSent() async {
        let fake = FakeAssistant(Array(repeating: .success("Tamam."), count: 15))
        let chat = ChatModel(assistant: fake)
        for index in 0..<15 { await chat.send("Mesaj \(index)") }
        #expect(fake.asked.last?.count == ChatModel.sentTurns)
        #expect(fake.asked.last?.last?.text == "Mesaj 14")
    }

    @Test func pickedItemsBecomeMealsWithCaloriesOnlyWhenTracked() {
        let estimate = MealEstimate(isFood: true, items: [
            EstimatedItem(name: "Mercimek çorbası", portion: "1 kase", kcal: 180),
            EstimatedItem(name: "Ekmek", portion: "", kcal: 70),
        ], note: "")
        let tracked = estimate.meals([0, 1], kind: .ogle, tracksCalories: true)
        #expect(tracked.map(\.title) == ["Mercimek çorbası (1 kase)", "Ekmek"])
        #expect(tracked.map(\.kcal) == [180, 70])
        #expect(tracked.allSatisfy { $0.kind == .ogle })
        let untracked = estimate.meals([1], kind: .aksam, tracksCalories: false)
        #expect(untracked.count == 1)
        #expect(untracked[0].kcal == nil)
    }

    @Test func aMealPhotoIsMadeSmallEnoughToSend() throws {
        let big = UIGraphicsImageRenderer(size: CGSize(width: 4000, height: 3000)).image { context in
            UIColor.orange.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4000, height: 3000))
        }
        let data = try #require(MealPhoto.jpeg(big))
        let small = try #require(UIImage(data: data))
        #expect(max(small.size.width, small.size.height) * small.scale <= MealPhoto.maxSide)
        // Comfortably under the server's limit once in base64.
        #expect(data.base64EncodedString().count < 2_000_000)
    }

    @Test func savedStateFromBeforeTheAssistantStillLoads() throws {
        let old = #"{"nickname":"Ece","avatar":0,"goals":[],"areas":[],"habits":[],"pace":"dengeli","calorieTracking":false,"cycleTracking":false,"onboarded":true,"days":{}}"#
        let state = try JSONDecoder().decode(UserState.self, from: Data(old.utf8))
        #expect(state.assistantConsent == nil)
    }
}
