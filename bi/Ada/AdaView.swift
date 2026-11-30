import SwiftUI

struct AdaView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "Your island is on its way",
                systemImage: "leaf",
                description: Text("Ada opens here once the daily screens are done.")
            )
            .background(Theme.background)
            .navigationTitle("Ada")
        }
    }
}

#Preview {
    AdaView()
}
