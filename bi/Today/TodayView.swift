import SwiftUI

struct TodayView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.medium) {
                    Text(Date.now, format: .dateTime.weekday(.wide).day().month(.wide))
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                    Card(title: "Check-in", detail: "Not logged yet", systemImage: "face.smiling")
                    Card(title: "Water", detail: "Not logged yet", systemImage: "drop")
                    Card(title: "Meals", detail: "Not logged yet", systemImage: "fork.knife")
                }
                .padding(Theme.Space.large)
            }
            .background(Theme.background)
            .navigationTitle("Today")
        }
    }
}

#Preview {
    TodayView()
}
