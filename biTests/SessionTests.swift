import Testing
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
}
