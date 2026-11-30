import SwiftUI

/// The first questions, asked once after consent: a name, what to focus on, and one goal.
struct OnboardingView: View {
    private enum Step: Int, CaseIterable {
        case intro
        case name
        case interests
        case goal
        case done
    }

    @Environment(AccountModel.self) private var account
    @State private var step = Step.intro
    @State private var answers = OnboardingAnswers()
    @FocusState private var nameIsFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.large) {
                    page
                }
                .padding(Theme.Space.large)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: Theme.Space.small) {
                if account.saveFailed {
                    MessageBox(text: "Could not save. Check your connection and try again.")
                }
                PrimaryButton(title: actionTitle, isBusy: account.isBusy, action: advance)
                    .disabled(!canAdvance)
                    .opacity(canAdvance ? 1 : 0.4)
            }
            .padding(.horizontal, Theme.Space.large)
            .padding(.vertical, Theme.Space.medium)
            .background(Theme.background)
        }
        .background(Theme.background)
        .animation(.default, value: step)
        .onAppear { answers.name = account.profile.displayName ?? "" }
    }

    /// Back and how far along, on the pages that ask something.
    @ViewBuilder private var header: some View {
        if step != .intro, step != .done {
            HStack(spacing: Theme.Space.medium) {
                Button {
                    step = Step(rawValue: step.rawValue - 1) ?? .intro
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.title3)
                        .foregroundStyle(Theme.textPrimary)
                        .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                }
                .accessibilityLabel("Back")
                ProgressView(value: Double(step.rawValue), total: Double(Step.goal.rawValue))
                    .tint(Theme.primary)
                    .accessibilityLabel("Step \(step.rawValue) of \(Step.goal.rawValue)")
            }
            .padding(.horizontal, Theme.Space.large)
            .padding(.top, Theme.Space.small)
        }
    }

    @ViewBuilder private var page: some View {
        switch step {
        case .intro:
            Illustration(name: "Illustration-growth", label: "")
                .accessibilityHidden(true)
            heading(
                eyebrow: "Welcome", title: "Let’s make bi’ yours.",
                hint: "A few quick questions help bi’ understand what matters to you. It takes less than a minute, and you can change your answers later."
            )
        case .name:
            heading(eyebrow: "About you", title: "What should we call you?", hint: nil)
            TextField("Your name", text: $answers.name)
                .textContentType(.givenName)
                .submitLabel(.continue)
                .focused($nameIsFocused)
                .onSubmit(advance)
                .font(Theme.Typeface.heading)
                .foregroundStyle(Theme.textPrimary)
                .padding(.horizontal, Theme.Space.medium)
                .frame(minHeight: Theme.Size.control)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.Radius.control)
                        .strokeBorder(nameIsFocused ? Theme.textSecondary : Theme.hairline)
                }
                .onAppear { nameIsFocused = true }
        case .interests:
            heading(eyebrow: "Interests", title: "What would you like to focus on?", hint: "Choose as many as you like.")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: Theme.Space.medium), GridItem(.flexible())], spacing: Theme.Space.medium) {
                ForEach(Interest.allCases, id: \.self) { interest in
                    InterestCard(interest: interest, isSelected: answers.interests.contains(interest)) {
                        if answers.interests.remove(interest) == nil { answers.interests.insert(interest) }
                    }
                }
            }
        case .goal:
            heading(eyebrow: "Your goal", title: "What matters most right now?", hint: "Pick one. You can change it anytime.")
            VStack(spacing: Theme.Space.small) {
                ForEach(PrimaryGoal.allCases, id: \.self) { goal in
                    OptionRow(title: goal.title, isSelected: answers.goal == goal) {
                        answers.goal = goal
                    }
                }
            }
        case .done:
            Illustration(name: "Illustration-welcome", label: "")
                .accessibilityHidden(true)
            heading(
                eyebrow: "All set", title: "You’re ready, \(answers.trimmedName).",
                hint: "bi’ will start small and learn what works for you, one day at a time."
            )
        }
    }

    private func heading(eyebrow: LocalizedStringKey, title: LocalizedStringKey, hint: LocalizedStringKey?) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.small) {
            Eyebrow(text: eyebrow)
            Text(title)
                .font(Theme.Typeface.title)
                .foregroundStyle(Theme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if let hint {
                Text(hint)
                    .font(.body)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }

    private var actionTitle: LocalizedStringKey {
        switch step {
        case .intro: "Let’s begin"
        case .done: "Enter bi’"
        default: "Continue"
        }
    }

    private var canAdvance: Bool {
        switch step {
        case .intro, .done: true
        case .name: !answers.trimmedName.isEmpty
        case .interests: !answers.interests.isEmpty
        case .goal: answers.goal != nil
        }
    }

    private func advance() {
        guard canAdvance else { return }
        switch step {
        case .goal:
            Task {
                if await account.completeOnboarding(answers) { step = .done }
            }
        case .done:
            account.enterApp()
        default:
            nameIsFocused = false
            step = Step(rawValue: step.rawValue + 1) ?? .done
        }
    }
}

/// One thing to focus on: a drawing and its name. Tapping it again takes it back.
private struct InterestCard: View {
    let interest: Interest
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Theme.Space.small) {
                Image(interest.illustration)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: 96)
                    .background(Theme.illustration)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
                    .overlay(alignment: .topTrailing) {
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title3)
                                .foregroundStyle(Theme.onPrimary, Theme.primary)
                                .padding(Theme.Space.small)
                        }
                    }
                Text(interest.title)
                    .font(Theme.Typeface.label)
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
            }
            .padding(Theme.Space.small)
            .background(isSelected ? Theme.surfaceSelected : Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.card)
                    .strokeBorder(isSelected ? Theme.primary : Theme.hairline)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// One of several answers, of which only one can be chosen.
struct OptionRow: View {
    let title: LocalizedStringResource
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.medium) {
                Text(title)
                    .font(Theme.Typeface.label)
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Theme.primary : Theme.textMuted)
            }
            .padding(.horizontal, Theme.Space.medium)
            .frame(minHeight: Theme.Size.control)
            .background(isSelected ? Theme.surfaceSelected : Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.control)
                    .strokeBorder(isSelected ? Theme.primary : Theme.hairline)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

extension Interest {
    var title: LocalizedStringResource {
        switch self {
        case .nutrition: "Nutrition"
        case .mentalWellbeing: "Mind & Mental Health"
        case .sleep: "Sleep"
        case .movement: "Movement"
        case .routine: "Routine & Productivity"
        case .generalWellbeing: "General Wellbeing"
        }
    }

    var illustration: String {
        switch self {
        case .nutrition: "Illustration-food"
        case .mentalWellbeing: "Illustration-calm"
        case .sleep: "Illustration-sleep"
        case .movement: "Illustration-movement"
        case .routine: "Illustration-journal"
        case .generalWellbeing: "Illustration-care"
        }
    }
}

extension PrimaryGoal {
    var title: LocalizedStringResource {
        switch self {
        case .moreEnergy: "Feel more energetic"
        case .healthierHabits: "Build healthier habits"
        case .betterNutrition: "Improve my nutrition"
        case .betterSleep: "Sleep better"
        case .manageStress: "Manage stress"
        case .balancedLife: "A more balanced life"
        }
    }
}
