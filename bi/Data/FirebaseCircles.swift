@preconcurrency import FirebaseAuth
@preconcurrency import FirebaseFirestore
@preconcurrency import FirebaseFunctions
import Foundation

/// The archipelago on Firebase. Membership, archipelagos and interactions are changed only by
/// the Cloud Functions in `backend/functions`; this class listens to them and writes nothing
/// but the person's own `profiles/{uid}` card.
final class FirebaseCircles: CircleBackend {
    private let db = Firestore.firestore()
    private let functions: Functions

    private var uid: String?
    private var today = ""
    /// The day the server files interactions under; see `DayKey.serverToday`.
    private var serverDay = ""
    private var onChange: ((Archipelago?) -> Void)?

    private var membershipListener: ListenerRegistration?
    private var circleListener: ListenerRegistration?
    private var interactionListeners: [ListenerRegistration] = []
    private var profileListeners: [String: ListenerRegistration] = [:]

    private var circle: (id: String, name: String, code: String, members: [String], drops: [String: Int])?
    private var cards: [String: ProfileCard] = [:]
    private var sent: [String: Set<InteractionKind>] = [:]
    private var received: [InteractionKind: Int] = [:]

    init(functions: Functions) {
        self.functions = functions
    }

    // MARK: Listening

    func observe(today: String, onChange: @escaping (Archipelago?) -> Void) {
        self.today = today
        self.onChange = onChange
        Task {
            guard let uid = try? await FirebaseSetup.uid() else {
                onChange(nil)
                return
            }
            self.uid = uid
            membershipListener = db.document("memberships/\(uid)").addSnapshotListener { [weak self] snapshot, _ in
                self?.follow(circleId: snapshot?.get("circleId") as? String)
            }
            listenToInteractions()
        }
    }

    func changeDay(_ today: String) {
        guard today != self.today || DayKey.serverToday != serverDay else { return }
        self.today = today
        sent = [:]
        received = [:]
        listenToInteractions()
        emit()
    }

    /// Today's interactions, sent and received. Replaces the listeners of an earlier day.
    private func listenToInteractions() {
        interactionListeners.forEach { $0.remove() }
        interactionListeners = []
        guard let uid else { return }
        serverDay = DayKey.serverToday
        let interactions = db.collection("interactions")
        interactionListeners = [
            interactions.whereField("from", isEqualTo: uid).whereField("day", isEqualTo: serverDay)
                .addSnapshotListener { [weak self] snapshot, _ in self?.sentChanged(snapshot?.documents ?? []) },
            interactions.whereField("to", isEqualTo: uid).whereField("day", isEqualTo: serverDay)
                .addSnapshotListener { [weak self] snapshot, _ in self?.receivedChanged(snapshot?.documents ?? []) },
        ]
    }

    private func follow(circleId: String?) {
        guard circleId != circle?.id || circleId == nil else { return }
        circleListener?.remove()
        circleListener = nil
        circle = nil
        guard let circleId else {
            followProfiles([])
            emit()
            return
        }
        circleListener = db.document("circles/\(circleId)").addSnapshotListener { [weak self] snapshot, _ in
            guard let self, let snapshot, snapshot.exists else { return }
            let members = snapshot.get("memberIds") as? [String] ?? []
            let drops = (snapshot.get("drops") as? [String: Any] ?? [:]).compactMapValues { ($0 as? NSNumber)?.intValue }
            circle = (circleId, snapshot.get("name") as? String ?? "", snapshot.get("code") as? String ?? "", members, drops)
            followProfiles(members.filter { $0 != self.uid })
            emit()
        }
    }

    private func followProfiles(_ ids: [String]) {
        for (id, listener) in profileListeners where !ids.contains(id) {
            listener.remove()
            profileListeners[id] = nil
            cards[id] = nil
        }
        for id in ids where profileListeners[id] == nil {
            profileListeners[id] = db.document("profiles/\(id)").addSnapshotListener { [weak self] snapshot, _ in
                guard let self, let data = snapshot?.data() else { return }
                cards[id] = ProfileCard(
                    nickname: data["nickname"] as? String ?? "",
                    level: (data["level"] as? NSNumber)?.intValue ?? 1,
                    streak: (data["streak"] as? NSNumber)?.intValue ?? 0,
                    drops: (data["drops"] as? NSNumber)?.intValue ?? 0,
                    done: (data["done"] as? NSNumber)?.intValue ?? 0,
                    total: (data["total"] as? NSNumber)?.intValue ?? 0,
                    day: data["day"] as? String ?? "")
                emit()
            }
        }
    }

    private func sentChanged(_ documents: [QueryDocumentSnapshot]) {
        var byNeighbor: [String: Set<InteractionKind>] = [:]
        for document in documents {
            guard let to = document.get("to") as? String,
                  let kind = (document.get("kind") as? String).flatMap(InteractionKind.init) else { continue }
            byNeighbor[to, default: []].insert(kind)
        }
        sent = byNeighbor
        emit()
    }

    private func receivedChanged(_ documents: [QueryDocumentSnapshot]) {
        var counts: [InteractionKind: Int] = [:]
        for document in documents {
            if let kind = (document.get("kind") as? String).flatMap(InteractionKind.init) { counts[kind, default: 0] += 1 }
        }
        received = counts
        emit()
    }

    private func emit() {
        guard let circle else {
            onChange?(nil)
            return
        }
        let neighbors = circle.members.compactMap { id -> Neighbor? in
            guard id != uid, let card = cards[id] else { return nil }
            return Neighbor(id: id, card: card, receivedDrops: circle.drops[id] ?? 0, today: today)
        }
        onChange?(Archipelago(id: circle.id, name: circle.name, code: circle.code,
                              neighbors: neighbors, sent: sent, received: received))
    }

    // MARK: Changing

    func publish(_ card: ProfileCard) async throws {
        guard !card.nickname.isEmpty else { return }
        let uid = try await FirebaseSetup.uid()
        try await db.document("profiles/\(uid)").setData([
            "nickname": card.nickname, "level": card.level, "streak": card.streak, "drops": card.drops,
            "done": card.done, "total": card.total, "day": card.day, "updatedAt": FieldValue.serverTimestamp(),
        ])
    }

    func create(name: String) async throws {
        try await call("createCircle", ["name": name], invalid: .invalidName)
    }

    func join(code: String) async throws {
        try await call("joinCircle", ["code": code], invalid: .invalidCode)
    }

    func leave() async throws {
        try await call("leaveCircle", [:], invalid: .offline)
    }

    func send(_ kind: InteractionKind, to neighbor: String) async throws {
        try await call("interact", ["to": neighbor, "kind": kind.rawValue], invalid: .offline)
    }

    func removeEverything() async throws {
        let uid = try await FirebaseSetup.uid()
        if circle != nil { try await leave() }
        try await db.document("profiles/\(uid)").delete()
        membershipListener?.remove()
        circleListener?.remove()
        interactionListeners.forEach { $0.remove() }
        profileListeners.values.forEach { $0.remove() }
        membershipListener = nil
        circleListener = nil
        interactionListeners = []
        profileListeners = [:]
        self.uid = nil
        circle = nil
        cards = [:]
        sent = [:]
        received = [:]
    }

    private func call(_ name: String, _ data: [String: String], invalid: CircleError) async throws {
        _ = try await FirebaseSetup.uid()
        do {
            _ = try await functions.httpsCallable(name).call(data)
        } catch let error as NSError where error.domain == FunctionsErrorDomain {
            throw switch FunctionsErrorCode(rawValue: error.code) {
            case .invalidArgument: invalid
            case .notFound: CircleError.notFound
            case .resourceExhausted: CircleError.full
            case .failedPrecondition: CircleError.alreadyMember
            case .alreadyExists: CircleError.alreadySent
            default: CircleError.offline
            }
        }
    }
}
