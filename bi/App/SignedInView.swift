import SwiftUI

/// Everything behind sign in, for one person. Loads the account first, asks for
/// consent if it is missing, then shows the three tabs.
struct SignedInView: View {
    @State private var account: AccountModel
    @State private var today: TodayModel
    @State private var insights: InsightsModel
    @State private var ada: AdaModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(SessionModel.self) private var session

    init(user: AuthUser, backend: Backend) {
        _account = State(initialValue: AccountModel(user: user, backend: backend))
        _today = State(initialValue: TodayModel(uid: user.id, backend: backend))
        _insights = State(initialValue: InsightsModel(uid: user.id, backend: backend))
        _ada = State(initialValue: AdaModel(uid: user.id, backend: backend))
    }

    var body: some View {
        Group {
            switch account.gate {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.background)
            case .failed:
                ContentUnavailableView {
                    Label("We can’t reach bi’ right now", systemImage: "wifi.slash")
                } actions: {
                    Button("Try again") {
                        Task { await account.load() }
                    }
                    Button("Sign out") {
                        session.signOut()
                    }
                }
                .background(Theme.background)
            case .needsConsent:
                ConsentView()
            case .needsOnboarding:
                OnboardingView()
            case .ready:
                tabs
                    .onAppear { today.start() }
                    .onDisappear { today.stop() }
            }
        }
        .environment(account)
        .environment(today)
        .environment(insights)
        .environment(ada)
        .task { await account.load() }
        .onChange(of: scenePhase) { _, phase in
            // A new calendar day may have started while the app was in the background.
            if phase == .active, account.gate == .ready { today.start() }
        }
    }

    /// The three places in the app. Anything new goes inside one of these.
    private var tabs: some View {
        TabView {
            Tab("Today", systemImage: "sun.max") {
                TodayView()
            }
            Tab("Ada", systemImage: "leaf") {
                AdaView()
            }
            Tab("You", systemImage: "person") {
                ProfileView()
            }
        }
        .tint(Theme.primary)
    }
}
