import Foundation
import HealthKit
import Observation
import Domain
import OSLog

/// Reads Apple Watch data through Apple Health on the phone. Read only.
@Observable
public final class HealthService {
    let store = HKHealthStore()
    public private(set) var requested = UserDefaults.standard.bool(forKey: "healthRequested")
    public private(set) var stepsToday: Int = 0
    public private(set) var activeEnergyToday: Int = 0
    public private(set) var sleepLastNightMinutes: Int = 0
    public private(set) var workoutsToday: Int = 0

    private let log = Logger(subsystem: "com.mcantuncer.dayvam", category: "health")

    public init() {}

    public var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    private var readTypes: Set<HKObjectType> {
        [
            HKObjectType.workoutType(),
            HKQuantityType(.heartRate),
            HKQuantityType(.stepCount),
            HKQuantityType(.activeEnergyBurned),
            HKCategoryType(.sleepAnalysis),
            HKQuantityType(.height),
            HKQuantityType(.bodyMass),
            HKCharacteristicType(.biologicalSex),
            HKCharacteristicType(.dateOfBirth),
        ]
    }

    public func requestAccess() async {
        guard isAvailable else { return }
        do {
            try await store.requestAuthorization(toShare: [], read: readTypes)
            requested = true
            UserDefaults.standard.set(true, forKey: "healthRequested")
            await refresh()
        } catch {
            log.error("Health authorization failed: \(error.localizedDescription, privacy: .public)")
            requested = false
        }
    }

    public func refresh() async {
        guard isAvailable, requested else { return }
        let start = Calendar.current.startOfDay(for: .now)
        stepsToday = Int(await sum(.stepCount, unit: .count(), from: start))
        activeEnergyToday = Int(await sum(.activeEnergyBurned, unit: .kilocalorie(), from: start))
        sleepLastNightMinutes = await sleepMinutes(endingAfter: start.addingTimeInterval(-6 * 3600))
        workoutsToday = await workoutCount(from: start)
    }

    private func sum(_ id: HKQuantityTypeIdentifier, unit: HKUnit, from start: Date) async -> Double {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: .now)
        let descriptor = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(id), predicate: predicate),
            options: .cumulativeSum
        )
        let result = try? await descriptor.result(for: store)
        return result?.sumQuantity()?.doubleValue(for: unit) ?? 0
    }

    private func sleepMinutes(endingAfter start: Date) async -> Int {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: .now)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: predicate)],
            sortDescriptors: []
        )
        let samples = (try? await descriptor.result(for: store)) ?? []
        let asleep = samples.filter { HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue).contains($0.value) }
        return Int(asleep.reduce(0) { $0 + $1.endDate.timeIntervalSince($1.startDate) } / 60)
    }

    private func workoutCount(from start: Date) async -> Int {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: .now)
        let descriptor = HKSampleQueryDescriptor(predicates: [.workout(predicate)], sortDescriptors: [])
        return ((try? await descriptor.result(for: store)) ?? []).count
    }
}
