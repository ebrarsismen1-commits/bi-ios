import SwiftUI

struct ProfileView: View {
    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        NavigationStack {
            List {
                LabeledContent("Version", value: version)
            }
            .navigationTitle("You")
        }
    }
}

#Preview {
    ProfileView()
}
