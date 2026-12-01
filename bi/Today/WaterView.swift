import SwiftUI

/// Today's water: the total, a few quick amounts, a custom one, and taking the last one back.
struct WaterView: View {
    @Environment(TodayModel.self) private var today
    @State private var custom = ""
    @FocusState private var customIsFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.large) {
                TodayHeading(eyebrow: "Water", title: "Small sips make a big difference.")
                Illustration(name: "Illustration-water", label: "", height: Theme.Size.hero * 0.75)
                    .accessibilityHidden(true)
                total
                if today.saveFailed {
                    MessageBox(text: "Could not save. Check your connection and try again.")
                }
                quickAdd
                customAmount
            }
            .padding(Theme.Space.large)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background)
        .navigationTitle("Water")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { customIsFocused = false }
            }
        }
        .onAppear { today.saveFailed = false }
    }

    /// The day's total, large, with the way to take the last amount back.
    private var total: some View {
        VStack(spacing: Theme.Space.small) {
            Eyebrow(text: "Today", color: Theme.textSecondary)
            Group {
                if !today.isLoaded {
                    ProgressView()
                        .accessibilityLabel("Loading your day…")
                } else {
                    Text(verbatim: TodayFormat.water(today.waterMl))
                        .font(Theme.Typeface.display)
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.center)
                        .contentTransition(.numericText())
                        .animation(.default, value: today.waterMl)
                }
            }
            .frame(minHeight: Theme.Size.control)
            if today.isLoaded, today.waterMl == 0 {
                Text("Not logged yet")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }
            if today.isSaving {
                Text("Saving…")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
            } else if let undo = today.undoWaterMl {
                TextButton(title: "Undo (−\(TodayFormat.water(undo)))", color: Theme.textAccent) {
                    Task { await today.undoWater() }
                }
                .accessibilityLabel("Undo last glass")
                .accessibilityValue(Text(verbatim: TodayFormat.water(undo)))
            }
        }
        .frame(maxWidth: .infinity)
        .todayCard(padding: Theme.Space.large)
    }

    private var quickAdd: some View {
        VStack(alignment: .leading, spacing: Theme.Space.medium) {
            Eyebrow(text: "Quick add", color: Theme.textSecondary)
            HStack(spacing: Theme.Space.medium) {
                ForEach(WaterAmount.quick, id: \.self) { ml in
                    Button {
                        Task { await today.addWater(ml) }
                    } label: {
                        Label {
                            Text(verbatim: TodayFormat.water(ml))
                        } icon: {
                            Image(systemName: "plus")
                        }
                    }
                    .buttonStyle(.pill(.secondary))
                    .disabled(today.isSaving || !today.canAddWater(ml))
                    .accessibilityLabel("Add \(TodayFormat.water(ml))")
                }
            }
        }
    }

    private var customAmount: some View {
        VStack(alignment: .leading, spacing: Theme.Space.medium) {
            Eyebrow(text: "Custom amount", color: Theme.textSecondary)
            TextField("Amount (ml)", text: $custom)
                .keyboardType(.numberPad)
                .focused($customIsFocused)
                .foregroundStyle(Theme.textPrimary)
                .padding(.horizontal, Theme.Space.medium)
                .frame(minHeight: Theme.Size.control)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.Radius.control)
                        .strokeBorder(customIsFocused ? Theme.textSecondary : Theme.hairline)
                }
            if !custom.isEmpty, customMl == nil {
                Text("Enter an amount between \(WaterAmount.custom.lowerBound) and \(WaterAmount.custom.upperBound) ml.")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
            }
            PrimaryButton(title: "Add", isBusy: false, action: addCustom)
                .disabled(!canAddCustom)
                .opacity(canAddCustom ? 1 : 0.4)
        }
    }

    private var customMl: Int? { WaterAmount.parse(custom) }

    private var canAddCustom: Bool {
        guard let ml = customMl else { return false }
        return !today.isSaving && today.canAddWater(ml)
    }

    private func addCustom() {
        guard let ml = customMl else { return }
        customIsFocused = false
        Task {
            if await today.addWater(ml) { custom = "" }
        }
    }
}
