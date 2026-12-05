@preconcurrency import FirebaseAuth
@preconcurrency import FirebaseFirestore
import Foundation

/// `users/{uid}` in Firestore. People join with a nickname only, so sign-in is anonymous.
/// The whole state is one JSON string for now; `backend/firestore.rules` limits each
/// person to their own document.
struct FirebaseStore: Store {
    private func reference() async throws -> DocumentReference {
        let auth = Auth.auth()
        let uid: String
        if let current = auth.currentUser {
            uid = current.uid
        } else {
            uid = try await auth.signInAnonymously().user.uid
        }
        return Firestore.firestore().collection("users").document(uid)
    }

    func load() async throws -> UserState? {
        let snapshot = try await reference().getDocument()
        guard let json = snapshot.data()?["state"] as? String else { return nil }
        return try JSONDecoder().decode(UserState.self, from: Data(json.utf8))
    }

    func save(_ state: UserState) async throws {
        let json = String(decoding: try JSONEncoder().encode(state), as: UTF8.self)
        try await reference().setData([
            "state": json,
            "nickname": state.nickname,
            "updatedAt": FieldValue.serverTimestamp(),
        ])
    }

    func deleteAll() async throws {
        try await reference().delete()
        try await Auth.auth().currentUser?.delete()
    }
}
