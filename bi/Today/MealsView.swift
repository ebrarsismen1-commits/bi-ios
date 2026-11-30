import SwiftUI

/// Today's meals: a short note per meal, nothing counted.
struct MealsView: View {
    @Environment(TodayModel.self) private var today
    @State private var type = MealType.snack
    @State private var description = ""

    var body: some View {
        List {
            Section("Add a meal") {
                Picker("Meal", selection: $type) {
                    ForEach(MealType.allCases, id: \.self) { type in
                        Text(type.title).tag(type)
                    }
                }
                TextField("What did you eat?", text: $description, axis: .vertical)
                    .lineLimit(1...4)
                Button("Add", action: add)
                    .disabled(description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || today.isSaving)
                if today.saveFailed {
                    Text("Could not save. Check your connection and try again.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.error)
                }
            }
            .listRowBackground(Theme.surface)

            Section("Today") {
                if today.meals.isEmpty {
                    Text("Not logged yet")
                        .foregroundStyle(Theme.textSecondary)
                }
                ForEach(today.meals) { meal in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(meal.type.title)
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                        Text(verbatim: meal.description)
                            .foregroundStyle(Theme.textPrimary)
                    }
                }
                .onDelete { offsets in
                    let meals = offsets.map { today.meals[$0] }
                    Task {
                        for meal in meals { await today.delete(meal) }
                    }
                }
            }
            .listRowBackground(Theme.surface)
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .tint(Theme.accent)
        .navigationTitle("Meals")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .onAppear { type = today.suggestedMealType }
    }

    private func add() {
        Task {
            if await today.addMeal(type: type, description: description) {
                description = ""
            }
        }
    }
}

extension MealType {
    var title: LocalizedStringResource {
        switch self {
        case .breakfast: "Breakfast"
        case .lunch: "Lunch"
        case .dinner: "Dinner"
        case .snack: "Snack"
        }
    }
}
