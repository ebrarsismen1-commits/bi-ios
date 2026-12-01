import FirebaseFirestore
import FirebaseFunctions
import Foundation

/// `Backend` on top of Firestore and the callable functions. Paths and field names
/// follow ILND `docs/security.md`; the security rules there check every write.
struct FirebaseBackend: Backend {
    static let consentTextVersion = "2026-09"

    let db: Firestore
    let functions: Functions

    private func user(_ uid: String) -> DocumentReference { db.collection("users").document(uid) }
    private func day(_ uid: String, _ date: String) -> DocumentReference { user(uid).collection("days").document(date) }
    private func meals(_ uid: String, _ date: String) -> CollectionReference { day(uid, date).collection("meals") }

    // MARK: Profile and consent

    func ensureProfile(uid: String, email: String) async throws {
        let reference = user(uid)
        guard try await !reference.getDocument(source: .server).exists else { return }
        try await reference.setData([
            "schemaVersion": 1,
            "uid": uid,
            "email": email,
            "onboarding": ["completed": false, "completedAt": NSNull()],
            "preferences": ["interests": [String](), "primaryGoal": NSNull()],
            "locale": Locale.current.language.languageCode?.identifier ?? "en",
            "timezone": TimeZone.current.identifier,
            "createdAt": FieldValue.serverTimestamp(),
            "updatedAt": FieldValue.serverTimestamp(),
        ])
    }

    func profile(uid: String) async throws -> Profile? {
        let snapshot = try await user(uid).getDocument()
        return snapshot.data().map(Profile.init(data:))
    }

    /// The rules accept the move to completed once, with the server's time, a name, an interest and a goal.
    func completeOnboarding(uid: String, name: String, interests: [Interest], goal: PrimaryGoal) async throws {
        try await user(uid).updateData([
            "displayName": name,
            "preferences": ["interests": interests.map(\.rawValue), "primaryGoal": goal.rawValue],
            "onboarding": ["completed": true, "completedAt": FieldValue.serverTimestamp()],
            "updatedAt": FieldValue.serverTimestamp(),
        ])
    }

    func saveDisplayName(uid: String, name: String) async throws {
        try await user(uid).updateData(["displayName": name, "updatedAt": FieldValue.serverTimestamp()])
    }

    /// The rules want the whole `preferences` map, a unique list of interests and the server's time.
    func savePreferences(uid: String, interests: [Interest], goal: PrimaryGoal) async throws {
        try await user(uid).updateData([
            "preferences": ["interests": interests.map(\.rawValue), "primaryGoal": goal.rawValue],
            "updatedAt": FieldValue.serverTimestamp(),
        ])
    }

    func consent(uid: String) async throws -> Consent? {
        let snapshot = try await user(uid).collection("consent").document("current").getDocument(source: .server)
        guard let data = snapshot.data(), let health = data["healthData"] as? Bool else { return nil }
        return Consent(healthData: health, aiTransfer: data["aiTransfer"] as? Bool ?? false)
    }

    /// A purpose whose answer changed gets the server time and a line in the append-only log.
    /// An unchanged one keeps its time; the rules refuse anything else.
    func saveConsent(uid: String, _ consent: Consent) async throws {
        let reference = user(uid).collection("consent").document("current")
        let previous = try await reference.getDocument(source: .server).data()
        let answers = ["healthData": consent.healthData, "aiTransfer": consent.aiTransfer]
        var data: [String: Any] = [
            "schemaVersion": 1,
            "textVersion": Self.consentTextVersion,
            "updatedAt": FieldValue.serverTimestamp(),
        ]
        let batch = db.batch()
        for (purpose, granted) in answers {
            data[purpose] = granted
            if let previous, previous[purpose] as? Bool == granted, let time = previous["\(purpose)At"] {
                data["\(purpose)At"] = time
            } else {
                data["\(purpose)At"] = FieldValue.serverTimestamp()
                batch.setData(
                    ["purpose": purpose, "granted": granted, "textVersion": Self.consentTextVersion, "at": FieldValue.serverTimestamp()],
                    forDocument: user(uid).collection("consent_log").document()
                )
            }
        }
        batch.setData(data, forDocument: reference)
        try await batch.commit()
    }

    // MARK: Days

    func observeDay(uid: String, date: String, onChange: @escaping @MainActor (Day?) -> Void) -> Cancel {
        let registration = day(uid, date).addSnapshotListener { snapshot, _ in
            guard let snapshot else { return }
            let day = snapshot.data().flatMap(Day.init(data:))
            Task { @MainActor in onChange(day) }
        }
        return { registration.remove() }
    }

    func save(_ patch: DayPatch, uid: String, date: String, timeZone: String) async throws {
        let reference = day(uid, date)
        // The day is created once, with the server's time. If another device made it first, the update below still applies.
        if try await !reference.getDocument().exists {
            try? await reference.setData([
                "date": date,
                "timezone": timeZone,
                "createdAt": FieldValue.serverTimestamp(),
                "updatedAt": FieldValue.serverTimestamp(),
            ])
        }
        try await reference.updateData(Self.updateData(for: patch))
    }

    func days(uid: String, from: String, through: String) async throws -> [Day] {
        let snapshot = try await user(uid).collection("days")
            .whereField("date", isGreaterThanOrEqualTo: from)
            .whereField("date", isLessThanOrEqualTo: through)
            .getDocuments()
        return snapshot.documents.compactMap { Day(data: $0.data()) }
    }

    nonisolated static func updateData(for patch: DayPatch) -> [String: Any] {
        var data: [String: Any] = ["updatedAt": FieldValue.serverTimestamp()]
        for (path, value) in patch.set {
            switch value {
            case .int(let number): data[path] = number
            case .bool(let flag): data[path] = flag
            case .map(let map): data[path] = map
            }
        }
        for (path, amount) in patch.add { data[path] = FieldValue.increment(Int64(amount)) }
        for path in patch.stamp { data[path] = FieldValue.serverTimestamp() }
        return data
    }

    // MARK: Meals

    func observeMeals(uid: String, date: String, onChange: @escaping @MainActor ([Meal]) -> Void) -> Cancel {
        let registration = meals(uid, date).addSnapshotListener { snapshot, _ in
            guard let snapshot else { return }
            let meals = snapshot.documents.compactMap { document -> Meal? in
                let data = document.data(with: .estimate)
                guard let type = (data["type"] as? String).flatMap(MealType.init(rawValue:)),
                      let description = data["description"] as? String else { return nil }
                return Meal(id: document.documentID, type: type, description: description, loggedAt: (data["loggedAt"] as? Timestamp)?.dateValue())
            }
            .sorted { ($0.loggedAt ?? .distantFuture) < ($1.loggedAt ?? .distantFuture) }
            Task { @MainActor in onChange(meals) }
        }
        return { registration.remove() }
    }

    func newMealID(uid: String, date: String) -> String {
        meals(uid, date).document().documentID
    }

    /// Meals are created only by the server, which validates them and keeps the day's limit.
    func saveMeal(uid: String, date: String, timeZone: String, id: String, type: MealType, description: String) async throws {
        _ = try await functions.httpsCallable("saveMealEntry").call([
            "date": date,
            "timezone": timeZone,
            "mealId": id,
            "meal": ["type": type.rawValue, "description": description],
        ] as [String: Any])
    }

    func deleteMeal(uid: String, date: String, id: String) async throws {
        try await meals(uid, date).document(id).delete()
    }

    // MARK: Insights

    func suggestions(uid: String) async throws -> [Suggestion] {
        let snapshot = try await user(uid).collection("recommendations")
            .order(by: "date", descending: true)
            .limit(to: 1)
            .getDocuments()
        guard let data = snapshot.documents.first?.data() else { return [] }
        let lists = (data["wellness"] as? [[String: Any]] ?? []) + (data["dataCompleteness"] as? [[String: Any]] ?? [])
        return lists.compactMap { ($0["actionKey"] as? String).flatMap(Suggestion.init(rawValue:)) }
    }

    // MARK: Ada

    func openAda() async throws {
        _ = try await functions.httpsCallable("bootstrapAdan").call([String: Any]())
    }

    func island(uid: String) async throws -> Island {
        async let wallet = user(uid).collection("wallet").document("current").getDocument()
        async let vitality = user(uid).collection("island_vitality").document("current").getDocument()
        async let inventory = user(uid).collection("inventory").getDocuments()
        return try await Island(
            coins: wallet.data()?["balance"] as? Int ?? 0,
            vitality: (vitality.data()?["state"] as? String).flatMap(Vitality.init(rawValue:)),
            ownedItemIDs: inventory.documents.compactMap { $0.data()["itemId"] as? String }
        )
    }

    func catalog() async throws -> [AdaItem] {
        try await db.collection("adan_items").getDocuments().documents
            .compactMap { AdaItem(data: $0.data()) }
            .sorted { ($0.price, $0.id) < ($1.price, $1.id) }
    }

    /// The same `requestID` never buys twice, so a retry after a lost answer is safe.
    func buy(_ item: AdaItem, requestID: String) async throws {
        _ = try await functions.httpsCallable("purchaseAdanItem").call([
            "requestId": requestID,
            "itemId": item.id,
            "variantId": item.variantID,
            "quantity": 1,
        ] as [String: Any])
    }

    // MARK: Account

    /// The server deletes the photos, the whole Firestore tree and then the Auth user.
    func deleteAccount() async throws {
        do {
            _ = try await functions.httpsCallable("deleteAccount").call([String: Any]())
        } catch let error as NSError where error.domain == FunctionsErrorDomain {
            let message = "\(error.localizedDescription) \(error.userInfo[FunctionsErrorDetailsKey] ?? "")"
            throw message.contains("recent-login") ? BackendError.recentLoginRequired : BackendError.failed
        }
    }
}
