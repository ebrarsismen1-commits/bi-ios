import SwiftUI

@main
struct BiApp: App {
    @State private var model = AppModel(remote: StoreFactory.makeRemote(), circles: StoreFactory.makeCircles())

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .preferredColorScheme(.light)
                .task { await model.load() }
                .task { await model.purchases.start() }
        }
    }
}

/// Loading, then onboarding until it is finished, then the tabs.
struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            if !model.isLoaded {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).background(Theme.ground)
            } else if !model.state.onboarded {
                OnboardingFlow()
            } else {
                TabView {
                    AdaView().tabItem { Label("Adam", systemImage: "leaf.fill") }
                    TodayView().tabItem { Label("Bugün", systemImage: "sun.max.fill") }
                    CircleView().tabItem { Label("Takımada", systemImage: "person.3.fill") }
                    ProfileView().tabItem { Label("Ben", systemImage: "person.fill") }
                }
            }
        }
        .tint(Theme.teal)
    }
}
