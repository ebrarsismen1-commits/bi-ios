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
    @State private var audio = SessionAudio()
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

    /// The moving figure of a movement step; before the start, the first step's.
    private var figure: String? {
        if beforeStart { return (session.intro + session.steps).first?.figure }
        return isFinished ? nil : current?.step.figure
    }

    private var stepLeft: Int { session.secondsLeftInStep(at: elapsed) }

    /// How far into the current step, 0 to 1, for the ring around the figure.
    private var stepProgress: Double {
        guard !beforeStart, !isFinished, let seconds = current?.step.seconds, seconds > 0 else { return 0 }
        return 1 - Double(stepLeft) / Double(seconds)
    }

    private var cue: String? {
        if isFinished { return nil }
        if beforeStart { return startNote }
        let next = session.hasMovement ? session.next(at: elapsed).map { "Sıradaki: \($0.text)" } : nil
        let lines = [current?.step.detail, next].compactMap { $0 }
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }

    private var startNote: String {
        [GuidedSession.safetyNote, session.note].compactMap { $0 }.joined(separator: "\n\n")
    }

    private func toggle(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(Theme.text(.body, .bold))
                .frame(width: 44, height: 44).background(Theme.tealDark, in: Circle())
        }
        .accessibilityLabel(label)
    }

    /// A movement step: the figure moves to the rhythm, the ring fills as the step runs out.
    private func movement(_ symbol: String) -> some View {
        VStack(spacing: 10) {
            ZStack {
                Circle().fill(Theme.tealDark).frame(width: 240, height: 240)
                Circle()
                    .trim(from: 0, to: stepProgress)
                    .stroke(Theme.pink, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 222, height: 222)
                    .animation(reduceMotion ? nil : .linear(duration: 1), value: elapsed)
                Image(systemName: symbol)
                    .font(Theme.display(96))
                    .foregroundStyle(Color.white)
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, options: .repeat(.periodic(delay: 0.6)), isActive: isRunning && !reduceMotion)
            }
            Text(beforeStart ? "Toplam \(session.minutes) dakika" : "\(stepLeft) sn · toplam \(remaining) kaldı")
                .font(Theme.text(.callout, .semibold))
                .foregroundStyle(Theme.onTeal)
                .monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(beforeStart ? "Toplam \(session.minutes) dakika" : "Bu adımda \(stepLeft) saniye, toplam \(remaining) kaldı")
    }

    var body: some View {
        VStack(spacing: 24) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.title).font(Theme.display(26))
                    Text(session.subtitle).font(Theme.text(.footnote)).foregroundStyle(Theme.onTeal)
                }
                Spacer()
                HStack(spacing: 8) {
                    toggle(audio.musicOn ? "music.note" : "speaker.slash.fill",
                           label: audio.musicOn ? "Müziği kapat" : "Müziği aç") {
                        audio.setMusic(!audio.musicOn, playing: isRunning)
                    }
                    if SessionSound.hasVoice(session) {
                        toggle(audio.voiceOn ? "person.wave.2.fill" : "person.slash.fill",
                               label: audio.voiceOn ? "Sesli yönlendirmeyi kapat" : "Sesli yönlendirmeyi aç") {
                            audio.setVoice(!audio.voiceOn)
                        }
                    }
                }
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(Theme.text(.body, .bold))
                        .frame(width: 44, height: 44).background(Theme.tealDark, in: Circle())
                }
                .accessibilityLabel("Kapat")
            }
            Spacer(minLength: 0)
            if let figure {
                movement(figure)
            } else {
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
            }
            VStack(spacing: 8) {
                Text(isFinished ? "Bitti. İstersen birkaç nefes daha burada kal." : (current?.step.text ?? ""))
                    .font(Theme.text(.title, .semibold))
                    .multilineTextAlignment(.center)
                    .frame(minHeight: 56)
                    .accessibilityAddTraits(.updatesFrequently)
                if let cue {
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
        .onChange(of: current?.index) { _, index in
            guard isRunning, let index, let text = current?.step.text else { return }
            audio.stepChanged(to: index)
            // The recorded voice already says the step; VoiceOver users without it still hear it.
            if !(audio.voiceOn && SessionSound.hasVoice(session)) {
                AccessibilityNotification.Announcement(text).post()
            }
        }
        .onAppear { audio.prepare(session) }
        .onChange(of: isRunning) { _, running in
            if running {
                audio.play()
                if let index = current?.index { audio.stepChanged(to: index) }
            } else {
                audio.pause()
            }
        }
        // Eyes can stay closed: the screen does not lock while the session runs.
        .onChange(of: isRunning) { _, running in UIApplication.shared.isIdleTimerDisabled = running }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            audio.stop()
        }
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
