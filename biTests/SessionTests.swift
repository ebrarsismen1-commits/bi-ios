import Testing
import UIKit
@testable import bi

struct SessionTests {
    @Test func everySessionEndsOnAWholeStep() {
        for session in Catalog.sessions {
            let intro = session.intro.reduce(0) { $0 + $1.seconds }
            let cycle = session.steps.reduce(0) { $0 + $1.seconds }
            #expect((session.totalSeconds - intro) % cycle == 0, "\(session.id) stops mid-step")
        }
    }

    @Test func theCircleFollowsTheBreath() throws {
        let breath = try #require(Catalog.sessions.first { $0.id == "nefes" })
        #expect(breath.step(at: 0)?.step.phase == .inhale)
        #expect(breath.step(at: 4)?.step.phase == .exhale)
        #expect(breath.step(at: 10)?.step.phase == .inhale)
        // No breath holding in the free session.
        #expect(breath.steps.allSatisfy { $0.phase != .still })
        #expect(BreathPhase.inhale.scale > BreathPhase.exhale.scale)
    }

    @Test func theIntroPlaysOnceThenTheBreathRepeats() throws {
        let sleep = try #require(Catalog.sessions.first { $0.id == "uyku" })
        #expect(sleep.step(at: 0)?.index == 0)
        #expect(sleep.step(at: 20)?.index == 1)
        #expect(sleep.step(at: 32)?.index == 1)
        #expect(sleep.step(at: 28)?.index == 2)
    }

    @Test func aStretchPlaysEachStepOnce() throws {
        let stretch = try #require(Catalog.sessions.first { $0.id == "esneme" })
        #expect(stretch.totalSeconds == 300)
        #expect(stretch.step(at: 299)?.index == stretch.steps.count - 1)
    }

    @MainActor
    @Test func finishingASessionTicksItsHabitOnce() throws {
        let model = AppModel(remote: nil)
        model.state.habits = Catalog.habits
        let breath = try #require(Catalog.sessions.first { $0.id == "nefes" })
        model.finish(breath)
        model.finish(breath)
        #expect(model.today.done == ["nefes"])
        // A session whose habit the person did not pick changes nothing.
        model.state.habits = []
        model.finish(try #require(Catalog.sessions.first { $0.id == "esneme" }))
        #expect(model.today.done == ["nefes"])
    }

    @Test func everySessionHasAUniqueID() {
        #expect(Set(Catalog.sessions.map(\.id)).count == Catalog.sessions.count)
    }

    @Test func everyGroupHasAFreeSessionToTry() {
        for category in SessionCategory.allCases {
            #expect(Catalog.sessions.contains { $0.category == category && $0.isFree }, "\(category) has nothing free")
        }
    }

    @Test func everyFigureAndGroupSymbolExists() {
        let figures = Catalog.sessions.flatMap { $0.intro + $0.steps }.compactMap(\.figure)
        for name in Set(figures + SessionCategory.allCases.map(\.symbol)) {
            #expect(UIImage(systemName: name) != nil, "\(name) is not an SF Symbol")
        }
    }

    @Test func movementSessionsCarryASafetyNote() {
        for session in Catalog.sessions where session.category == .guc || session.category == .kardiyo {
            #expect(session.note != nil, "\(session.id) has no note")
            #expect(session.hasMovement)
        }
    }

    @Test func theStepCountdownAndTheNextStepFollowTheTimeline() throws {
        let strength = try #require(Catalog.sessions.first { $0.id == "guc" })
        let first = strength.steps[0].seconds
        #expect(strength.secondsLeftInStep(at: 0) == first)
        #expect(strength.secondsLeftInStep(at: first - 1) == 1)
        #expect(strength.next(at: 0)?.text == strength.steps[1].text)
        #expect(strength.next(at: strength.totalSeconds - 1) == nil)
        // On a repeating breath, the countdown starts again every cycle.
        let breath = try #require(Catalog.sessions.first { $0.id == "nefes" })
        #expect(breath.secondsLeftInStep(at: 11) == 3)
    }

    @Test func todaySuggestsTheFourFirstSessions() {
        #expect(Catalog.featured.map(\.id) == ["nefes", "sabah", "esneme", "uyku"])
        #expect(Catalog.featured.filter(\.isFree).map(\.id) == ["nefes"])
    }

    @Test func theSubtitleSaysTheRealLength() {
        for session in Catalog.sessions where session.subtitle.contains("dakika") {
            #expect(session.subtitle.hasSuffix("\(session.minutes) dakika"), "\(session.id): \(session.subtitle)")
        }
    }

    @Test func everySessionHasItsMusicInTheApp() {
        for session in Catalog.sessions {
            #expect(SessionSound.url(SessionSound.music(for: session), ext: "m4a") != nil, "\(session.id) has no music")
        }
    }

    @Test func everyMeditationStepIsSpoken() {
        for session in Catalog.sessions where session.category == .meditasyon {
            for index in 0..<(session.intro.count + session.steps.count) {
                let name = SessionSound.voiceName(session: session.id, index: index)
                #expect(SessionSound.url(name, ext: "mp3") != nil, "\(name).mp3 is missing")
            }
            #expect(SessionSound.hasVoice(session))
        }
        // Movement sessions have music only.
        #expect(!SessionSound.hasVoice(Catalog.sessions.first { $0.id == "guc" }!))
    }

    @Test func theSoundButtonsHaveTheirSymbols() {
        for name in ["music.note", "speaker.slash.fill", "person.wave.2.fill", "person.slash.fill"] {
            #expect(UIImage(systemName: name) != nil, "\(name)")
        }
    }
}
