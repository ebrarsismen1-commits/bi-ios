import Foundation
import Observation

/// One food Gemini saw on the plate or read in the description.
nonisolated struct EstimatedItem: Codable, Hashable, Sendable {
    var name: String
    var portion: String
    var kcal: Int
}

/// What `analyzeMeal` answers: the foods with approximate calories, or `isFood` false.
nonisolated struct MealEstimate: Codable, Equatable, Sendable {
    var isFood: Bool
    var items: [EstimatedItem]
    var note: String

    /// The picked items as meals of one kind. Calories go along only when the person tracks them.
    func meals(_ picked: Set<Int>, kind: MealKind, tracksCalories: Bool) -> [Meal] {
        items.indices.filter(picked.contains).map { index in
            let item = items[index]
            let title = item.portion.isEmpty ? item.name : "\(item.name) (\(item.portion))"
            return Meal(kind: kind, title: String(title.prefix(60)), kcal: tracksCalories ? item.kcal : nil)
        }
    }
}

/// One message in the chat. The conversation stays on the device and goes with each question.
nonisolated struct ChatTurn: Identifiable, Equatable, Sendable {
    enum Role: String, Sendable { case user, model }

    let id = UUID()
    var role: Role
    var text: String
}

nonisolated enum AssistantError: Error, Equatable, Sendable {
    case limitReached, busy, noAnswer, offline

    var message: String {
        switch self {
        case .limitReached: "Bugünlük bu kadar. Yarın yine buradayım."
        case .busy: "Şu an çok yoğunum. Birazdan tekrar dener misin?"
        case .noAnswer: "Buna yanıt veremiyorum. Başka türlü sorabilirsin."
        case .offline: "Bağlanamadım. İnternetini kontrol edip tekrar dene."
        }
    }
}

/// Gemini, behind the Cloud Functions `analyzeMeal` and `chat`. Nothing sent is stored.
protocol Assistant: Sendable {
    /// A description, a JPEG photo or both.
    func estimateMeal(text: String?, jpeg: Data?) async throws -> MealEstimate
    /// The answer to the last turn, which is the person's.
    func reply(to turns: [ChatTurn]) async throws -> String
}

/// The chat screen's state. Kept only in memory: closing the app ends the conversation.
@Observable
final class ChatModel {
    static let maxLength = 1000
    /// What the server reads of a long conversation; older turns are not sent.
    static let sentTurns = 20

    private(set) var turns: [ChatTurn] = []
    private(set) var isSending = false
    private(set) var error: AssistantError?
    private let assistant: Assistant

    init(assistant: Assistant) {
        self.assistant = assistant
    }

    static func canSend(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty && trimmed.count <= maxLength
    }

    /// Adds the person's message and waits for bi's answer. False when nothing was sent.
    @discardableResult
    func send(_ text: String) async -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isSending, Self.canSend(trimmed) else { return false }
        error = nil
        turns.append(ChatTurn(role: .user, text: trimmed))
        isSending = true
        defer { isSending = false }
        do {
            let answer = try await assistant.reply(to: Array(turns.suffix(Self.sentTurns)))
            turns.append(ChatTurn(role: .model, text: answer))
        } catch {
            self.error = error as? AssistantError ?? .offline
        }
        return true
    }

    /// Sends the last message again after an error.
    func retry() async {
        guard let last = turns.last, last.role == .user, !isSending else { return }
        turns.removeLast()
        await send(last.text)
    }
}
