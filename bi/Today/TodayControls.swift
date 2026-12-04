import SwiftUI

// Pieces the Today screens share. They follow `Theme` and the controls in `Shared`.

/// The top of a screen: a small line, a serif title and an optional sentence.
struct TodayHeading: View {
    let eyebrow: LocalizedStringKey
    let title: LocalizedStringKey
    var hint: LocalizedStringKey?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.small) {
            Eyebrow(text: eyebrow)
            Text(title)
                .font(Theme.Typeface.title)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let hint {
                Text(hint)
                    .font(.body)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension View {
    /// A white card with a hairline, like every other card in the app.
    func todayCard(padding: CGFloat = Theme.Space.medium, isSelected: Bool = false) -> some View {
        self
            .padding(padding)
            .background(isSelected ? Theme.surfaceSelected : Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.card)
                    .strokeBorder(isSelected ? Theme.primary : Theme.hairline)
            }
    }
}

/// How long the night was, in half hours. VoiceOver reads it as one adjustable value.
struct SleepLengthInput: View {
    @Binding var minutes: Int
    /// The large version stands alone at the top of the sleep screen.
    var isLarge = false

    var body: some View {
        HStack(spacing: Theme.Space.medium) {
            RoundIconButton(systemImage: "minus", label: "Less sleep") {
                minutes = SleepLength.moved(minutes, by: -1)
            }
            .disabled(minutes <= SleepLength.range.lowerBound)
            VStack(spacing: Theme.Space.xSmall) {
                Text("Sleep")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                Text(verbatim: TodayFormat.sleep(minutes: minutes))
                    .font(isLarge ? Theme.Typeface.title : Theme.Typeface.heading)
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.center)
                    .contentTransition(.numericText())
                    .animation(.default, value: minutes)
            }
            .frame(maxWidth: .infinity)
            RoundIconButton(systemImage: "plus", label: "More sleep") {
                minutes = SleepLength.moved(minutes, by: 1)
            }
            .disabled(minutes >= SleepLength.range.upperBound)
        }
        .todayCard(padding: isLarge ? Theme.Space.large : Theme.Space.medium)
        .sensoryFeedback(.selection, trigger: minutes)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sleep")
        .accessibilityValue(Text(verbatim: TodayFormat.sleep(minutes: minutes)))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: minutes = SleepLength.moved(minutes, by: 1)
            case .decrement: minutes = SleepLength.moved(minutes, by: -1)
            @unknown default: break
            }
        }
    }
}

/// A score from 1 to 10 as ten buttons in two rows. VoiceOver reads it as one adjustable value.
struct ScoreInput: View {
    let title: LocalizedStringKey
    let systemImage: String
    var tint = Theme.Tint.accent
    @Binding var value: Int

    private let columns = Array(repeating: GridItem(.flexible(), spacing: Theme.Space.small), count: 5)

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.medium) {
            HStack(spacing: Theme.Space.small) {
                Image(systemName: systemImage)
                    .foregroundStyle(tint.ink)
                    .frame(width: Theme.Space.xLarge, height: Theme.Space.xLarge)
                    .background(tint.soft, in: Circle())
                Text(title)
                    .font(Theme.Typeface.label)
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: Theme.Space.small)
                Text(value, format: .number)
                    .font(Theme.Typeface.heading)
                    .foregroundStyle(Theme.textPrimary)
                    .contentTransition(.numericText())
            }
            LazyVGrid(columns: columns, spacing: Theme.Space.small) {
                ForEach(Array(DayPatch.scores), id: \.self) { score in
                    Button {
                        value = score
                    } label: {
                        Text(score, format: .number)
                            .font(Theme.Typeface.label)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .foregroundStyle(score == value ? Theme.surface : Theme.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: Theme.Size.compactControl)
                            .background(score == value ? tint.ink : Theme.background, in: RoundedRectangle(cornerRadius: Theme.Radius.small))
                            .overlay {
                                if score != value {
                                    RoundedRectangle(cornerRadius: Theme.Radius.small).strokeBorder(Theme.hairline)
                                }
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .todayCard()
        .sensoryFeedback(.selection, trigger: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("\(value) of 10")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(value + 1, DayPatch.scores.upperBound)
            case .decrement: value = max(value - 1, DayPatch.scores.lowerBound)
            @unknown default: break
            }
        }
    }
}

/// A round button that holds only a symbol. `label` is what VoiceOver says.
struct RoundIconButton: View {
    let systemImage: String
    let label: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title3.weight(.medium))
                .foregroundStyle(Theme.textPrimary)
                .frame(minWidth: Theme.Size.control, minHeight: Theme.Size.control)
                .background(Theme.background, in: Circle())
                .overlay { Circle().strokeBorder(Theme.hairline) }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

nonisolated enum TodayFormat {
    /// "250 mL", in the device's own format.
    static func water(_ ml: Int) -> String {
        Measurement(value: Double(ml), unit: UnitVolume.milliliters)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided))
    }

    /// "7 hr, 30 min", in the device's own format.
    static func sleep(minutes: Int) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }
}
