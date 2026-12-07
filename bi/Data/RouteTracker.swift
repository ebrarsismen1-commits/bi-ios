import CoreLocation
import Foundation
import Observation
import UIKit

/// One GPS fix, reduced to what the route needs.
nonisolated struct RoutePoint: Equatable, Sendable {
    let latitude: Double
    let longitude: Double
    /// Horizontal accuracy in meters; negative when the fix is invalid.
    let accuracy: Double
    let time: Date

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }

    func meters(to other: RoutePoint) -> Double {
        CLLocation(latitude: latitude, longitude: longitude)
            .distance(from: CLLocation(latitude: other.latitude, longitude: other.longitude))
    }
}

/// A workout recorded with GPS: the route, the distance and the time spent moving.
/// Pausing starts a new segment, so no distance is counted across a pause.
nonisolated struct RouteLog: Sendable {
    let kind: WorkoutKind
    private(set) var segments: [[RoutePoint]] = [[]]
    private(set) var meters: Double = 0
    private(set) var isPaused = false
    /// Seconds spent before the last pause.
    private var earlier: TimeInterval = 0
    private var runningSince: Date?

    /// Fixes less accurate than this are dropped (meters).
    static let maxAccuracy = 25.0
    /// Steps shorter than this are GPS jitter while standing still (meters).
    static let minStep = 2.0

    init(kind: WorkoutKind, start: Date) {
        self.kind = kind
        runningSince = start
    }

    /// Adds a fix to the route. False when it is dropped: paused, inaccurate, or a jump.
    @discardableResult
    mutating func add(_ point: RoutePoint) -> Bool {
        guard !isPaused, point.accuracy >= 0, point.accuracy <= Self.maxAccuracy else { return false }
        if let last = segments[segments.count - 1].last {
            let step = last.meters(to: point)
            let seconds = point.time.timeIntervalSince(last.time)
            guard seconds > 0, step >= Self.minStep, step / seconds <= kind.maxSpeed else { return false }
            meters += step
        }
        segments[segments.count - 1].append(point)
        return true
    }

    mutating func pause(at date: Date) {
        guard !isPaused, let runningSince else { return }
        earlier += date.timeIntervalSince(runningSince)
        self.runningSince = nil
        isPaused = true
    }

    mutating func resume(at date: Date) {
        guard isPaused else { return }
        runningSince = date
        isPaused = false
        segments.append([])
    }

    /// Seconds spent moving, pauses left out.
    func elapsed(at date: Date) -> TimeInterval {
        earlier + (runningSince.map { max(date.timeIntervalSince($0), 0) } ?? 0)
    }

    /// The workout to save, with calories estimated like a workout logged by hand.
    func workout(at date: Date) -> Workout {
        let minutes = max(Int((elapsed(at: date) / 60).rounded()), 1)
        return Workout(kind: kind, minutes: minutes, tempo: .orta,
                       kcal: kind.estimate(minutes: minutes, tempo: .orta), meters: Int(meters.rounded()))
    }
}

/// How the live screen writes distance, time and pace.
nonisolated enum RouteFormat {
    private static let turkish = Locale(identifier: "tr_TR")

    static func distance(_ meters: Double) -> String {
        if meters < 1000 { return "\(Int(meters.rounded())) m" }
        return (meters / 1000).formatted(.number.precision(.fractionLength(2)).locale(turkish)) + " km"
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let total = max(Int(seconds), 0)
        let hours = total / 3600, minutes = total / 60 % 60, rest = total % 60
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, rest) : String(format: "%d:%02d", minutes, rest)
    }

    /// km/h for cycling, time per 500 m for rowing, time per km for the rest. A dash until
    /// there is enough distance to say.
    static func pace(_ kind: WorkoutKind, meters: Double, seconds: TimeInterval) -> String {
        guard meters >= 50, seconds > 0 else { return "–" }
        switch kind {
        case .bisiklet:
            return (meters / seconds * 3.6).formatted(.number.precision(.fractionLength(1)).locale(turkish)) + " km/sa"
        case .kurek:
            return duration(seconds / meters * 500) + " /500 m"
        default:
            return duration(seconds / meters * 1000) + " /km"
        }
    }

    static func paceTitle(_ kind: WorkoutKind) -> String {
        switch kind {
        case .bisiklet: "Hız"
        case .kurek: "500 m"
        default: "Tempo"
        }
    }
}

/// Records a route with the phone's GPS. The route stays on the phone; only the distance is
/// saved, with the workout.
@Observable
final class RouteTracker {
    enum Phase: Equatable { case idle, running, paused, finished, denied }

    private(set) var phase = Phase.idle
    private(set) var log: RouteLog?
    private(set) var hasFix = false

    private var updates: Task<Void, Never>?
    private var session: CLServiceSession?
    private var background: CLBackgroundActivitySession?

    /// Whether the app may keep recording with the screen locked.
    static var runsInBackground: Bool {
        (Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String])?.contains("location") == true
    }

    func start(_ kind: WorkoutKind) {
        log = RouteLog(kind: kind, start: .now)
        phase = .running
        hasFix = false
        session = CLServiceSession(authorization: .whenInUse)
        if Self.runsInBackground {
            background = CLBackgroundActivitySession()
        } else {
            // Without background location the recording stops when the screen locks.
            UIApplication.shared.isIdleTimerDisabled = true
        }
        updates = Task { [weak self] in
            do {
                for try await update in CLLocationUpdate.liveUpdates(.fitness) {
                    guard let self else { return }
                    if update.authorizationDenied || update.authorizationDeniedGlobally || update.authorizationRestricted {
                        self.stop()
                        self.phase = .denied
                        return
                    }
                    if let location = update.location { self.receive(location) }
                }
            } catch {}
        }
    }

    func pause() {
        log?.pause(at: .now)
        phase = .paused
    }

    func resume() {
        log?.resume(at: .now)
        phase = .running
    }

    /// Stops recording; the result waits in `workout` to be saved or thrown away.
    func finish() {
        log?.pause(at: .now)
        stop()
        phase = .finished
    }

    var workout: Workout? { log?.workout(at: .now) }

    func reset() {
        stop()
        log = nil
        phase = .idle
    }

    private func receive(_ location: CLLocation) {
        hasFix = true
        log?.add(RoutePoint(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude,
                            accuracy: location.horizontalAccuracy, time: location.timestamp))
    }

    private func stop() {
        updates?.cancel()
        updates = nil
        background?.invalidate()
        background = nil
        session?.invalidate()
        session = nil
        UIApplication.shared.isIdleTimerDisabled = false
    }
}
