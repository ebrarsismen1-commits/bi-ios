@preconcurrency import FirebaseFunctions
import Foundation

/// `analyzeMeal` and `chat` in `backend/functions`, which ask Gemini with the server's key.
final class FirebaseAssistant: Assistant {
    private let functions: Functions

    init(functions: Functions) {
        self.functions = functions
    }

    func estimateMeal(text: String?, jpeg: Data?) async throws -> MealEstimate {
        var data: [String: String] = [:]
        if let text { data["text"] = text }
        if let jpeg { data["image"] = jpeg.base64EncodedString() }
        let result = try await call("analyzeMeal", data)
        let json = try JSONSerialization.data(withJSONObject: result)
        return try JSONDecoder().decode(MealEstimate.self, from: json)
    }

    func reply(to turns: [ChatTurn]) async throws -> String {
        let messages = turns.map { ["role": $0.role.rawValue, "text": $0.text] }
        let result = try await call("chat", ["messages": messages])
        guard let reply = (result as? [String: Any])?["reply"] as? String else { throw AssistantError.noAnswer }
        return reply
    }

    private func call(_ name: String, _ data: sending [String: Any]) async throws -> Any {
        _ = try await FirebaseSetup.uid()
        do {
            return try await functions.httpsCallable(name).call(data).data
        } catch let error as NSError where error.domain == FunctionsErrorDomain {
            throw switch FunctionsErrorCode(rawValue: error.code) {
            case .resourceExhausted: AssistantError.limitReached
            case .unavailable, .deadlineExceeded: AssistantError.busy
            case .failedPrecondition, .invalidArgument: AssistantError.noAnswer
            default: AssistantError.offline
            }
        }
    }
}
