import Foundation
import Testing
@testable import bi

/// An auth backend that lives in memory. `verifyOnServer()` plays the part of
/// the person opening the link in their email.
final class FakeAuthClient: AuthClient {
    var currentUser: AuthUser?
    var failure: AuthFailure?
    var verificationEmailsSent = 0
    var resetEmailsSent: [String] = []
    private var accounts: [String: String] = [:]
    private var verifiedOnServer: Set<String> = []

    func addAccount(email: String, password: String, verified: Bool) {
        accounts[email] = password
        if verified { verifiedOnServer.insert(email) }
    }

    func verifyOnServer(_ email: String) {
        verifiedOnServer.insert(email)
    }

    func signIn(email: String, password: String) async throws {
        try failIfAsked()
        guard accounts[email] == password else { throw AuthFailure.wrongCredentials }
        currentUser = user(email)
    }

    func createAccount(email: String, password: String) async throws {
        try failIfAsked()
        guard accounts[email] == nil else { throw AuthFailure.emailInUse }
        accounts[email] = password
        currentUser = user(email)
        verificationEmailsSent += 1
    }

    func sendVerificationEmail() async throws {
        try failIfAsked()
        verificationEmailsSent += 1
    }

    func sendPasswordReset(email: String) async throws {
        try failIfAsked()
        guard accounts[email] != nil else { throw AuthFailure.wrongCredentials }
        resetEmailsSent.append(email)
    }

    func reloadUser() async throws {
        try failIfAsked()
        if let email = currentUser?.email { currentUser = user(email) }
    }

    func reauthenticate(password: String) async throws {
        try failIfAsked()
        guard let email = currentUser?.email, accounts[email] == password else { throw AuthFailure.wrongCredentials }
    }

    func signOut() throws {
        try failIfAsked()
        currentUser = nil
    }

    private func user(_ email: String) -> AuthUser {
        AuthUser(id: "uid-\(email)", email: email, isEmailVerified: verifiedOnServer.contains(email))
    }

    private func failIfAsked() throws {
        if let failure { throw failure }
    }
}

struct SessionModelTests {
    let email = "ada@example.com"
    let password = "long-enough"

    @Test func startsSignedOutWithoutAUser() {
        #expect(SessionModel(client: FakeAuthClient()).state == .signedOut)
    }

    @Test func startsSignedInWhenAVerifiedUserIsRemembered() {
        let client = FakeAuthClient()
        let user = AuthUser(id: "1", email: email, isEmailVerified: true)
        client.currentUser = user
        #expect(SessionModel(client: client).state == .signedIn(user))
    }

    @Test func startsAtVerificationWhenTheRememberedUserIsUnverified() {
        let client = FakeAuthClient()
        client.currentUser = AuthUser(id: "1", email: email, isEmailVerified: false)
        #expect(SessionModel(client: client).state == .needsEmailVerification(email: email))
    }

    @Test func creatingAnAccountSendsTheEmailAndWaitsForVerification() async {
        let client = FakeAuthClient()
        let session = SessionModel(client: client)
        await session.createAccount(email: " \(email) ", password: password)
        #expect(session.state == .needsEmailVerification(email: email))
        #expect(client.verificationEmailsSent == 1)
        #expect(session.notice == nil)
        #expect(!session.isBusy)
    }

    @Test func continuingBeforeOpeningTheLinkStaysAtVerification() async {
        let client = FakeAuthClient()
        let session = SessionModel(client: client)
        await session.createAccount(email: email, password: password)
        await session.confirmVerification()
        #expect(session.state == .needsEmailVerification(email: email))
        #expect(session.notice == .notVerifiedYet)
    }

    @Test func continuingAfterOpeningTheLinkSignsIn() async {
        let client = FakeAuthClient()
        let session = SessionModel(client: client)
        await session.createAccount(email: email, password: password)
        client.verifyOnServer(email)
        await session.confirmVerification()
        #expect(session.state == .signedIn(AuthUser(id: "uid-\(email)", email: email, isEmailVerified: true)))
        #expect(session.notice == nil)
    }

    @Test func signingInWithAVerifiedAccountSignsIn() async {
        let client = FakeAuthClient()
        client.addAccount(email: email, password: password, verified: true)
        let session = SessionModel(client: client)
        await session.signIn(email: email, password: password)
        #expect(session.state == .signedIn(AuthUser(id: "uid-\(email)", email: email, isEmailVerified: true)))
    }

    @Test func signingInWithAnUnverifiedAccountStopsAtVerification() async {
        let client = FakeAuthClient()
        client.addAccount(email: email, password: password, verified: false)
        let session = SessionModel(client: client)
        await session.signIn(email: email, password: password)
        #expect(session.state == .needsEmailVerification(email: email))
    }

    @Test func aWrongPasswordStaysSignedOutAndSaysSo() async {
        let client = FakeAuthClient()
        client.addAccount(email: email, password: password, verified: true)
        let session = SessionModel(client: client)
        await session.signIn(email: email, password: "something-else")
        #expect(session.state == .signedOut)
        #expect(session.notice == .wrongCredentials)
    }

    @Test func signingOutReturnsToSignedOut() async {
        let client = FakeAuthClient()
        client.addAccount(email: email, password: password, verified: true)
        let session = SessionModel(client: client)
        await session.signIn(email: email, password: password)
        session.signOut()
        #expect(session.state == .signedOut)
        #expect(client.currentUser == nil)
    }

    @Test func thePasswordIsConfirmedBeforeSomethingIrreversible() async {
        let client = FakeAuthClient()
        client.addAccount(email: email, password: password, verified: true)
        let session = SessionModel(client: client)
        await session.signIn(email: email, password: password)
        #expect(await !session.confirmPassword("something-else"))
        #expect(session.notice == .wrongCredentials)
        #expect(await !session.confirmPassword(""))
        #expect(await session.confirmPassword(password))
        #expect(session.notice == nil)
    }

    @Test func formsAreCheckedBeforeTheServerIsAsked() async {
        let client = FakeAuthClient()
        let session = SessionModel(client: client)
        await session.signIn(email: "", password: password)
        #expect(session.notice == .emailMissing)
        await session.signIn(email: "not-an-email", password: password)
        #expect(session.notice == .emailInvalid)
        await session.signIn(email: email, password: "")
        #expect(session.notice == .passwordMissing)
        await session.createAccount(email: email, password: "short")
        #expect(session.notice == .passwordTooShort)
        #expect(session.state == .signedOut)
        #expect(client.verificationEmailsSent == 0)
    }

    @Test func anExistingEmailCannotBeUsedAgain() async {
        let client = FakeAuthClient()
        client.addAccount(email: email, password: password, verified: true)
        let session = SessionModel(client: client)
        await session.createAccount(email: email, password: password)
        #expect(session.state == .signedOut)
        #expect(session.notice == .emailInUse)
    }

    @Test func resendingWaitsAMinuteBetweenEmails() async {
        let client = FakeAuthClient()
        var clock = Date(timeIntervalSince1970: 0)
        let session = SessionModel(client: client, now: { clock })
        await session.createAccount(email: email, password: password)

        await session.resendVerification()
        #expect(session.notice == .waitBeforeResending)
        #expect(client.verificationEmailsSent == 1)

        clock += SessionModel.resendInterval
        await session.resendVerification()
        #expect(session.notice == .verificationSent)
        #expect(client.verificationEmailsSent == 2)
    }

    @Test func aResetLinkIsSentToAnAccount() async {
        let client = FakeAuthClient()
        client.addAccount(email: "a@b.co", password: "long-enough", verified: true)
        let session = SessionModel(client: client)
        await session.sendPasswordReset(email: " a@b.co ")
        #expect(client.resetEmailsSent == ["a@b.co"])
        #expect(session.notice == .resetSent)
        #expect(session.notice?.isError == false)
    }

    @Test func anUnknownEmailGetsTheSameAnswer() async {
        let client = FakeAuthClient()
        let session = SessionModel(client: client)
        await session.sendPasswordReset(email: "nobody@b.co")
        #expect(client.resetEmailsSent.isEmpty)
        #expect(session.notice == .resetSent)
    }

    @Test func aResetNeedsAValidEmailAndSaysWhenTheServerFails() async {
        let client = FakeAuthClient()
        let session = SessionModel(client: client)
        await session.sendPasswordReset(email: "not-an-email")
        #expect(session.notice == .emailInvalid)
        client.failure = .network
        await session.sendPasswordReset(email: "a@b.co")
        #expect(session.notice == .network)
    }

    @Test func serverFailuresBecomeNotices() async {
        let client = FakeAuthClient()
        client.addAccount(email: email, password: password, verified: true)
        client.failure = .network
        let session = SessionModel(client: client)
        await session.signIn(email: email, password: password)
        #expect(session.state == .signedOut)
        #expect(session.notice == .network)
        #expect(!session.isBusy)
    }

    @Test func wrongCredentialsAreOnlyNamedAtSignIn() {
        #expect(SessionModel.notice(for: .wrongCredentials, wrongCredentials: .wrongCredentials) == .wrongCredentials)
        #expect(SessionModel.notice(for: .wrongCredentials, wrongCredentials: .generic) == .generic)
        #expect(SessionModel.notice(for: .unknown, wrongCredentials: .wrongCredentials) == .generic)
        #expect(SessionModel.notice(for: .tooManyRequests, wrongCredentials: .generic) == .tooManyRequests)
    }
}
