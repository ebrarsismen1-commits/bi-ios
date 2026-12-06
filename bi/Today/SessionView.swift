import Combine
import SwiftUI

/// Plays a guided session: one instruction at a time with a breathing circle and a countdown.
struct SessionView: View {
    let session: GuidedSession
    /// Called once when the session runs to the end.
    var onFinish: () -> Void = {}
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var elapsed = 0
    @State private var isRunning = false
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var isFinished: Bool { elapsed >= session.totalSeconds }

    /// The step the session is in, and its position in the list.
    private var current: (index: Int, step: SessionStep)? { session.step(at: elapsed) }

    /// The circle follows the breath; before the start and with Reduce Motion it stays still.
    private var circleScale: Double {
        guard isRunning, !reduceMotion else { return 0.8 }
        return current?.step.phase.scale ?? 0.8
    }

    private var remaining: String {
        let left = max(session.totalSeconds - elapsed, 0)
        return String(format: "%d.%02d", left / 60, left % 60)
    }

    private var beforeStart: Bool { elapsed == 0 && !isRunning }

    private var startNote: String {
        [GuidedSession.safetyNote, session.note].compactMap { $0 }.joined(separator: "\n\n")
    }

    var body: some View {
        VStack(spacing: 24) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.title).font(Theme.display(26))
                    Text(session.subtitle).font(Theme.text(.footnote)).foregroundStyle(Theme.onTeal)
                }
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(Theme.text(.body, .bold))
                        .frame(width: 44, height: 44).background(Theme.tealDark, in: Circle())
                }
                .accessibilityLabel("Kapat")
            }
            Spacer(minLength: 0)
            ZStack {
                Circle().fill(Theme.tealDark).frame(width: 240, height: 240)
                Circle().fill(Theme.pink)
                    .frame(width: 200, height: 200)
                    .scaleEffect(circleScale)
                    .animation(.easeInOut(duration: Double(current?.step.seconds ?? 4)), value: current?.index)
                    .animation(.easeInOut(duration: 0.6), value: isRunning)
                Text(remaining).font(Theme.display(34)).foregroundStyle(Theme.ink).monospacedDigit()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Kalan süre \(remaining)")
            VStack(spacing: 8) {
                Text(isFinished ? "Bitti. İstersen birkaç nefes daha burada kal." : (current?.step.text ?? ""))
                    .font(Theme.text(.title, .semibold))
                    .multilineTextAlignment(.center)
                    .frame(minHeight: 56)
                    .accessibilityAddTraits(.updatesFrequently)
                if !isFinished, let cue = beforeStart ? startNote : current?.step.detail {
                    Text(cue)
                        .font(Theme.text(.footnote))
                        .foregroundStyle(Theme.onTeal)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            // Room for the longest note, so the circle does not move when the note goes.
            .frame(minHeight: 150, alignment: .top)
            Spacer(minLength: 0)
            PrimaryButton(title: isFinished ? "Kapat" : (isRunning ? "Duraklat" : (elapsed == 0 ? "Başla" : "Devam et")),
                          kind: .pink) {
                if isFinished { dismiss() } else { isRunning.toggle() }
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .padding(.bottom, 16)
        .foregroundStyle(Color.white)
        .background(Theme.teal.ignoresSafeArea())
        // Light status bar on teal; every color here is fixed, so nothing else changes.
        .preferredColorScheme(.dark)
        .sensoryFeedback(.impact(weight: .light), trigger: current?.index)
        .onChange(of: current?.index) { _, _ in
            guard isRunning, let text = current?.step.text else { return }
            AccessibilityNotification.Announcement(text).post()
        }
        // Eyes can stay closed: the screen does not lock while the session runs.
        .onChange(of: isRunning) { _, running in UIApplication.shared.isIdleTimerDisabled = running }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .onReceive(timer) { _ in
            guard isRunning else { return }
            if elapsed < session.totalSeconds { elapsed += 1 }
            if isFinished {
                isRunning = false
                onFinish()
            }
        }
    }
}
