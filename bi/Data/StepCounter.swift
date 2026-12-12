import Foundation
import HealthKit
import Observation

/// Today's step count, read from the Health app. Read only: bi' never writes to Health and
/// does not save the number anywhere.
@Observable
final class StepCounter {
    enum Access { case unavailable, notAsked, asked }

    private(set) var access: Access = .notAsked
    /// Nil until Health has answered.
    private(set) var today: Int?

    private let store = HKHealthStore()
    private let stepType = HKQuantityType(.stepCount)

    /// Finds out whether the person was already asked, and reads today's steps if so.
    /// Never shows the permission sheet.
    func refresh() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            access = .unavailable
            return
        }
        let status = try? await store.statusForAuthorizationRequest(toShare: [], read: [stepType])
        access = status == .unnecessary ? .asked : .notAsked
        if access == .asked { await read() }
    }

    /// Shows Health's permission sheet, then reads.
    func connect() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            access = .unavailable
            return
        }
        try? await store.requestAuthorization(toShare: [], read: [stepType])
        access = .asked
        await read()
    }

    /// Health does not say whether reading was refused; a refusal simply reads as no steps.
    private func read() async {
        let range = Self.todayRange(now: .now, calendar: .current)
        let predicate = HKSamplePredicate.quantitySample(
            type: stepType,
            predicate: HKQuery.predicateForSamples(withStart: range.start, end: range.end))
        let query = HKStatisticsQueryDescriptor(predicate: predicate, options: .cumulativeSum)
        let sum = try? await query.result(for: store)?.sumQuantity()?.doubleValue(for: .count())
        today = Int(sum ?? 0)
    }

    /// From local midnight to now.
    static func todayRange(now: Date, calendar: Calendar) -> DateInterval {
        DateInterval(start: calendar.startOfDay(for: now), end: now)
    }

    /// The one line under the Apple Health card's title: where the connection stands.
    static func statusLine(_ access: Access, steps: Int?) -> String {
        switch access {
        case .unavailable: "Bu cihazda Apple Sağlık yok."
        case .notAsked: "Bağlı değil. Bağlarsan bugünkü adımların burada görünür."
        case .asked: steps.map { "Bağlı · bugün \(format($0)) adım" } ?? "Bağlı"
        }
    }

    /// "8.432": grouped the Turkish way.
    static func format(_ steps: Int) -> String {
        steps.formatted(.number.grouping(.automatic).locale(Locale(identifier: "tr_TR")))
    }
}
