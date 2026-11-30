import Foundation
import Observation

/// One line shown under a form: what went wrong, or what just happened.
enum AuthNotice: Equatable {
    case emailMissing
    case emailInvalid
    case passwordMissing
    case passwordTooShort
    case emailInUse
    case weakPassword
    case wrongCredentials
    case disabled
    case tooManyRequests
    case network
    case notAllowed
    case generic
    case notVerifiedYet
    case verificationSent
    case waitBeforeResending
    case resetSent

    /// Everything except "sent" is shown as an error.
    var isError: Bool {
        self != .verificationSent && self != .resetSent
    }

    var text: LocalizedStringResource {
        switch self {
        case .emailMissing: "Enter your email address."
        case .emailInvalid: "That doesn’t look like a valid email address."
        case .passwordMissing: "Enter your password."
        case .passwordTooShort: "Use at least 8 characters."
        case .emailInUse: "An account with this email already exists. Try signing in instead."
        case .weakPassword: "Please choose a stronger password (at least 8 characters)."
        case .wrongCredentials: "That email and password don’t match. Please try again."
        case .disabled: "This account has been disabled. Please contact support."
        case .tooManyRequests: "Too many attempts. Please wait a moment and try again."
        case .network: "We couldn’t reach the server. Check your connection and try again."
        case .notAllowed: "This sign-in method isn’t available right now."
        case .generic: "Something went wrong. Please try again."
        case .notVerifiedYet: "Open the verification link in your email first."
        case .verificationSent: "Verification email sent."
        case .waitBeforeResending: "Wait a minute before sending again."
        case .resetSent: "If an account exists for that email, a reset link is on its way."
        }
    }
}

/// Who is using the app right now. Views read `state` and call the methods;
/// nothing here knows about Firebase.
@Observable
final class SessionModel {
    enum State: Equatable {
        case signedOut
        /// An account exists but its email is not verified. The backend refuses
        /// every read and write until it is, so the app stops here.
        case needsEmailVerification(email: String?)
        case signedIn(AuthUser)
    }

    static let minimumPasswordLength = 8
    static let resendInterval: TimeInterval = 60

    private(set) var state: State
    private(set) var isBusy = false
    var notice: AuthNotice?

    private let client: AuthClient
    private let now: () -> Date
    private var verificationSentAt: Date?

    init(client: AuthClient, now: @escaping () -> Date = Date.init) {
        self.client = client
        self.now = now
        state = Self.state(for: client.currentUser)
    }

    func signIn(email: String, password: String) async {
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        if let problem = Self.emailProblem(email) ?? (password.isEmpty ? .passwordMissing : nil) {
            notice = problem
            return
        }
        await run(wrongCredentials: .wrongCredentials) {
            try await client.signIn(email: email, password: password)
        }
    }

    func createAccount(email: String, password: String) async {
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let tooShort = password.count < Self.minimumPasswordLength
        if let problem = Self.emailProblem(email) ?? (tooShort ? .passwordTooShort : nil) {
            notice = problem
            return
        }
        await run {
            try await client.createAccount(email: email, password: password)
            verificationSentAt = now()
        }
    }

    /// "I verified, continue": moves to signed in only if the server agrees.
    func confirmVerification() async {
        await run {
            try await client.reloadUser()
        }
        if notice == nil, case .needsEmailVerification = state {
            notice = .notVerifiedYet
        }
    }

    func resendVerification() async {
        if let sentAt = verificationSentAt, now().timeIntervalSince(sentAt) < Self.resendInterval {
            notice = .waitBeforeResending
            return
        }
        await run {
            try await client.sendVerificationEmail()
            verificationSentAt = now()
            notice = .verificationSent
        }
    }

    /// Asks for a reset link. An unknown email gets the same answer, so this never
    /// reveals whether an account exists.
    func sendPasswordReset(email: String) async {
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        if let problem = Self.emailProblem(email) {
            notice = problem
            return
        }
        await run {
            do {
                try await client.sendPasswordReset(email: email)
            } catch AuthFailure.wrongCredentials {
                // Same answer as for an email that has an account.
            }
            notice = .resetSent
        }
    }

    /// Proves it is still the same person before something that cannot be undone.
    func confirmPassword(_ password: String) async -> Bool {
        guard !password.isEmpty else {
            notice = .passwordMissing
            return false
        }
        var confirmed = false
        await run(wrongCredentials: .wrongCredentials) {
            try await client.reauthenticate(password: password)
            confirmed = true
        }
        return confirmed
    }

    func signOut() {
        do {
            try client.signOut()
            notice = nil
        } catch {
            notice = .generic
        }
        verificationSentAt = nil
        state = Self.state(for: client.currentUser)
    }

    /// Runs one auth call, then reads the state back from the client.
    /// Wrong credentials say so only at sign in, so an email is never revealed elsewhere.
    private func run(wrongCredentials: AuthNotice = .generic, _ work: () async throws -> Void) async {
        guard !isBusy else { return }
        isBusy = true
        notice = nil
        do {
            try await work()
        } catch {
            notice = Self.notice(for: error as? AuthFailure ?? .unknown, wrongCredentials: wrongCredentials)
        }
        state = Self.state(for: client.currentUser)
        isBusy = false
    }

    static func state(for user: AuthUser?) -> State {
        guard let user else { return .signedOut }
        return user.isEmailVerified ? .signedIn(user) : .needsEmailVerification(email: user.email)
    }

    static func emailProblem(_ email: String) -> AuthNotice? {
        if email.isEmpty { return .emailMissing }
        let looksValid = email.wholeMatch(of: /[^@\s]+@[^@\s]+\.[^@\s]+/) != nil
        return looksValid ? nil : .emailInvalid
    }

    static func notice(for failure: AuthFailure, wrongCredentials: AuthNotice) -> AuthNotice {
        switch failure {
        case .invalidEmail: .emailInvalid
        case .emailInUse: .emailInUse
        case .weakPassword: .weakPassword
        case .wrongCredentials: wrongCredentials
        case .disabled: .disabled
        case .tooManyRequests: .tooManyRequests
        case .network: .network
        case .notAllowed: .notAllowed
        case .unknown: .generic
        }
    }
}
