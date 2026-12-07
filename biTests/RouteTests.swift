import Foundation
import Testing
@testable import bi

struct RouteTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    /// About 11 meters of latitude.
    private let step = 0.0001

    private func point(_ index: Int, seconds: Double, accuracy: Double = 5, latitude: Double? = nil) -> RoutePoint {
        RoutePoint(latitude: latitude ?? 41 + Double(index) * step, longitude: 29, accuracy: accuracy,
                   time: start.addingTimeInterval(seconds))
    }

    /// `#expect` cannot call a mutating method itself.
    private func add(_ log: inout RouteLog, _ point: RoutePoint) -> Bool { log.add(point) }

    @Test func distanceAddsUpAlongTheRoute() {
        var log = RouteLog(kind: .kosu, start: start)
        for index in 0...10 { log.add(point(index, seconds: Double(index) * 4)) }
        // Ten steps of ~11 m.
        #expect(abs(log.meters - 111) < 2)
        #expect(log.segments.count == 1 && log.segments[0].count == 11)
    }

    @Test func inaccurateFixesAndJumpsAreDropped() {
        var log = RouteLog(kind: .yuruyus, start: start)
        #expect(add(&log, point(0, seconds: 0)))
        #expect(!add(&log, point(1, seconds: 5, accuracy: 60)))
        #expect(!add(&log, point(1, seconds: 5, accuracy: -1)))
        // 1 km in 10 seconds is not walking.
        #expect(!add(&log, point(0, seconds: 10, latitude: 41.009)))
        // Standing still: under two meters is jitter.
        #expect(!add(&log, point(0, seconds: 15, latitude: 41.000005)))
        #expect(add(&log, point(1, seconds: 20)))
        #expect(abs(log.meters - 11) < 1)
    }

    @Test func aBikeMayGoFasterThanARunner() {
        // ~111 m in 8 s is 50 km/h.
        var bike = RouteLog(kind: .bisiklet, start: start)
        bike.add(point(0, seconds: 0))
        bike.add(point(10, seconds: 8))
        var run = RouteLog(kind: .kosu, start: start)
        run.add(point(0, seconds: 0))
        run.add(point(10, seconds: 8))
        #expect(bike.meters > 100)
        #expect(run.meters == 0)
    }

    @Test func pausesLeaveOutTimeAndDistance() {
        var log = RouteLog(kind: .kosu, start: start)
        log.add(point(0, seconds: 0))
        log.add(point(1, seconds: 5))
        log.pause(at: start.addingTimeInterval(60))
        #expect(!add(&log, point(2, seconds: 70)))
        log.resume(at: start.addingTimeInterval(120))
        // Far from the last point, but a new segment starts: nothing is counted across the pause.
        log.add(point(50, seconds: 125))
        log.add(point(51, seconds: 130))
        #expect(log.segments.count == 2)
        #expect(abs(log.meters - 22) < 2)
        #expect(log.elapsed(at: start.addingTimeInterval(180)) == 120)
    }

    @Test func aRecordingBecomesAWorkoutWithItsDistance() {
        var log = RouteLog(kind: .kurek, start: start)
        log.add(point(0, seconds: 0))
        log.add(point(10, seconds: 60))
        let workout = log.workout(at: start.addingTimeInterval(30 * 60))
        #expect(workout.kind == .kurek)
        #expect(workout.minutes == 30)
        #expect(workout.kcal == WorkoutKind.kurek.estimate(minutes: 30, tempo: .orta))
        #expect(abs((workout.meters ?? 0) - 111) <= 1)
    }

    @Test func aShortRecordingStillCountsAMinute() {
        let log = RouteLog(kind: .yuruyus, start: start)
        #expect(log.workout(at: start.addingTimeInterval(10)).minutes == 1)
    }

    @Test func workoutsSavedBeforeGPSStillLoad() throws {
        let old = #"{"id":"a","kind":"kosu","minutes":20,"tempo":"orta","kcal":200}"#
        let workout = try JSONDecoder().decode(Workout.self, from: Data(old.utf8))
        #expect(workout.meters == nil)
    }

    @Test func distanceTimeAndPaceReadNaturally() {
        #expect(RouteFormat.distance(820) == "820 m")
        #expect(RouteFormat.distance(5240) == "5,24 km")
        #expect(RouteFormat.duration(65) == "1:05")
        #expect(RouteFormat.duration(3725) == "1:02:05")
        #expect(RouteFormat.pace(.kosu, meters: 1000, seconds: 330) == "5:30 /km")
        #expect(RouteFormat.pace(.kurek, meters: 1000, seconds: 240) == "2:00 /500 m")
        #expect(RouteFormat.pace(.bisiklet, meters: 10000, seconds: 1800) == "20,0 km/sa")
        #expect(RouteFormat.pace(.kosu, meters: 20, seconds: 10) == "–")
    }
}
