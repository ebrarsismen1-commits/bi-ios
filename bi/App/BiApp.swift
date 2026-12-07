import SwiftUI

@main
struct BiApp: App {
    @State private var model = AppModel(
        remote: StoreFactory.makeRemote(), circles: StoreFactory.makeCircles(), assistant: StoreFactory.makeAssistant()
    )

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .task { await model.load() }
                .task { await model.purchases.start() }
        }
    }
}

/// Loading, then onboarding until it is finished, then the tabs.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if !model.isLoaded {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).background(Theme.ground)
                    .preferredColorScheme(.light)
            } else if !model.state.onboarded {
                OnboardingFlow()
            } else if model.needsHealthConsent {
                HealthConsentView { model.giveHealthConsent() }
                    .preferredColorScheme(.light)
            } else {
                TabView {
                    AdaView().tabItem { Label("Ada", systemImage: "leaf.fill") }
                    TodayView().tabItem { Label("Bugün", systemImage: "sun.max.fill") }
                    SessionsView().tabItem { Label("Seanslar", systemImage: "figure.mind.and.body") }
                    CircleView().tabItem { Label("Takımada", systemImage: "person.3.fill") }
                    ProfileView().tabItem { Label("Ben", systemImage: "person.fill") }
                }
                .preferredColorScheme(.light)
            }
        }
        .tint(Theme.teal)
        // A day that ends while the app is open, or while it waits in the background.
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: DispatchQueue.main)) { _ in
            Task { await model.dayMayHaveChanged() }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                Task { await model.dayMayHaveChanged() }
                // A subscription can run out without a transaction update while the app sleeps.
                Task { await model.purchases.refresh() }
            case .background:
                Task { await model.flush() }
            default:
                break
            }
        }
    }
}
