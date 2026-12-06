import Combine
import SwiftUI

/// Plays a guided session: one instruction at a time with a breathing circle and a countdown.
struct SessionView: View {
    let session: GuidedSession
    @Environment(\.dismiss) private var dismiss

    @State private var elapsed = 0
    @State private var isRunning = false
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var cycleLength: Int { max(session.steps.reduce(0) { $0 + $1.seconds }, 1) }
    private var isFinished: Bool { elapsed >= session.totalSeconds }

    /// The step the session is in, and its position in the list.
    private var current: (index: Int, step: SessionStep)? {
        var position = elapsed % cycleLength
        for (index, step) in session.steps.enumerated() {
            if position < step.seconds { return (index, step) }
            position -= step.seconds
        }
        guard let first = session.steps.first else { return nil }
        return (0, first)
    }

    private var remaining: String {
        let left = max(session.totalSeconds - elapsed, 0)
        return String(format: "%d.%02d", left / 60, left % 60)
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
                    .scaleEffect(isRunning && (current?.index ?? 0) % 2 == 0 ? 1 : 0.6)
                    .animation(.easeInOut(duration: Double(current?.step.seconds ?? 4)), value: current?.index)
                    .animation(.easeInOut(duration: 0.6), value: isRunning)
                Text(remaining).font(Theme.display(34)).foregroundStyle(Theme.ink).monospacedDigit()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Kalan süre \(remaining)")
            Text(isFinished ? "Bitti. Kendine iyi baktın." : (current?.step.text ?? ""))
                .font(Theme.text(.title, .semibold))
                .multilineTextAlignment(.center)
                .frame(minHeight: 56)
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
        .onReceive(timer) { _ in
            guard isRunning else { return }
            if elapsed < session.totalSeconds { elapsed += 1 }
            if isFinished { isRunning = false }
        }
    }
}
