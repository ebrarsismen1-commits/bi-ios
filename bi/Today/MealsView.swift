import SwiftUI

/// Today's meals: a short note per meal, nothing counted.
struct MealsView: View {
    @Environment(TodayModel.self) private var today
    @State private var type = MealType.snack
    @State private var description = ""
    @State private var mealToDelete: Meal?
    @FocusState private var noteIsFocused: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The four kinds side by side; two rows when the text is very large.
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: Theme.Space.small, alignment: .top), count: typeSize.isAccessibilitySize ? 2 : 4)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.large) {
                TodayHeading(eyebrow: "Meals", title: "What did you eat?", hint: "A short note is enough. Nothing is counted.")
                form
                list
            }
            .padding(Theme.Space.large)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background)
        .navigationTitle("Meals")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { noteIsFocused = false }
            }
        }
        .confirmationDialog("Delete this meal?", isPresented: isConfirmingDelete, titleVisibility: .visible, presenting: mealToDelete) { meal in
            Button("Delete", role: .destructive) {
                Task { await today.delete(meal) }
            }
            Button("Cancel", role: .cancel) {}
        }
        .onAppear {
            today.saveFailed = false
            type = today.suggestedMealType
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: Theme.Space.medium) {
            Eyebrow(text: "Add a meal", color: Theme.textSecondary)
            LazyVGrid(columns: columns, spacing: Theme.Space.small) {
                ForEach(MealType.allCases, id: \.self) { choice in
                    MealTypeTile(type: choice, isSelected: type == choice) { type = choice }
                }
            }
            .sensoryFeedback(.selection, trigger: type)
            TextField("What did you eat?", text: $description, axis: .vertical)
                .lineLimit(3...8)
                .focused($noteIsFocused)
                .foregroundStyle(Theme.textPrimary)
                .padding(Theme.Space.medium)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.Radius.control)
                        .strokeBorder(noteIsFocused ? Theme.textSecondary : Theme.hairline)
                }
                .accessibilityLabel("What did you eat?")
            if today.saveFailed {
                MessageBox(text: "Could not save. Check your connection and try again.")
            }
            PrimaryButton(title: "Add", isBusy: today.isSaving, action: add)
                .disabled(!canAdd)
                .opacity(canAdd || today.isSaving ? 1 : 0.4)
        }
    }

    @ViewBuilder private var list: some View {
        VStack(alignment: .leading, spacing: Theme.Space.medium) {
            Eyebrow(text: "Today", color: Theme.textSecondary)
            if !today.isLoaded {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: Theme.Size.control)
                    .accessibilityLabel("Loading your day…")
            } else if today.meals.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Space.medium) {
                    Illustration(name: "Illustration-food", label: "", height: Theme.Size.hero * 0.6)
                        .accessibilityHidden(true)
                    Text("Not logged yet")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                        .padding(.horizontal, Theme.Space.small)
                        .padding(.bottom, Theme.Space.small)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .todayCard(padding: Theme.Space.small)
            } else {
                ForEach(today.meals) { meal in
                    MealRow(meal: meal) { mealToDelete = meal }
                        .disabled(today.isSaving)
                }
            }
        }
    }

    private var isConfirmingDelete: Binding<Bool> {
        Binding(get: { mealToDelete != nil }, set: { if !$0 { mealToDelete = nil } })
    }

    private var canAdd: Bool {
        !today.isSaving && !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func add() {
        guard canAdd else { return }
        Task {
            if await today.addMeal(type: type, description: description) {
                description = ""
                noteIsFocused = false
            }
        }
    }
}

/// One kind of meal to choose: its symbol over its name. The chosen one is filled.
private struct MealTypeTile: View {
    let type: MealType
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: Theme.Space.small) {
                Image(systemName: type.systemImage)
                    .font(.title3)
                    .foregroundStyle(isSelected ? Theme.onPrimary : Theme.Tint.sun.ink)
                    .accessibilityHidden(true)
                Text(type.title)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(isSelected ? Theme.onPrimary : Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(.horizontal, Theme.Space.xSmall)
            .frame(maxWidth: .infinity, minHeight: Theme.Size.thumbnail)
            .background(isSelected ? Theme.primary : Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
            .overlay {
                if !isSelected { RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(Theme.hairline) }
            }
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// One logged meal with the button that removes it.
private struct MealRow: View {
    let meal: Meal
    let delete: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.medium) {
            SymbolBadge(systemImage: meal.type.systemImage, tint: .sun)
            VStack(alignment: .leading, spacing: Theme.Space.xSmall) {
                HStack(spacing: Theme.Space.small) {
                    Text(meal.type.title)
                    if let loggedAt = meal.loggedAt {
                        Text(verbatim: "·")
                        Text(loggedAt, format: .dateTime.hour().minute())
                    }
                }
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                Text(verbatim: meal.description)
                    .font(.body)
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button(action: delete) {
                Image(systemName: "trash")
                    .foregroundStyle(Theme.textMuted)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete meal")
        }
        .todayCard()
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

    var systemImage: String {
        switch self {
        case .breakfast: "sunrise"
        case .lunch: "sun.max"
        case .dinner: "moon"
        case .snack: "leaf"
        }
    }
}
