import Domain
import Foundation
import HealthKit

/// Body numbers found in Apple Health. Anything missing stays nil.
public struct BodyReading: Equatable, Sendable {
    public var sex: Sex?
    public var birthYear: Int?
    public var heightCm: Double?
    public var weightKg: Double?
    /// Average over the last 30 days that have steps.
    public var averageSteps: Int?
    public var sleep: SleepSchedule?

    public init() {}
}

extension HealthService {
    /// Asks for what is not allowed yet, then reads the numbers the plan needs.
    /// Health does not say which types were declined; those just come back empty.
    public func readBody() async -> BodyReading {
        await requestAccess()
        var reading = BodyReading()
        guard requested else { return reading }
        reading.sex = switch try? store.biologicalSex().biologicalSex {
        case .male: .male
        case .female: .female
        default: nil
        }
        reading.birthYear = (try? store.dateOfBirthComponents())?.year
        reading.heightCm = await latest(.height, unit: .meterUnit(with: .centi))
        reading.weightKg = await latest(.bodyMass, unit: .gramUnit(with: .kilo))
        reading.averageSteps = await averageSteps(days: 30)
        reading.sleep = await sleepSchedule(days: 21)
        return reading
    }

    private func latest(_ id: HKQuantityTypeIdentifier, unit: HKUnit) async -> Double? {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(id))],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1
        )
        return try? await descriptor.result(for: store).first?.quantity.doubleValue(for: unit)
    }

    /// Full days only, and at least a week of them.
    private func averageSteps(days: Int) async -> Int? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        guard let start = calendar.date(byAdding: .day, value: -days, to: today) else { return nil }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: today)
        let descriptor = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(.stepCount), predicate: predicate),
            options: .cumulativeSum,
            anchorDate: today,
            intervalComponents: DateComponents(day: 1)
        )
        guard let result = try? await descriptor.result(for: store) else { return nil }
        let counts = result.statistics().compactMap { $0.sumQuantity()?.doubleValue(for: .count()) }.filter { $0 > 0 }
        guard counts.count >= 7 else { return nil }
        return Int((counts.reduce(0, +) / Double(counts.count) / 100).rounded()) * 100
    }

    private func sleepSchedule(days: Int) async -> SleepSchedule? {
        guard let start = Calendar.current.date(byAdding: .day, value: -days, to: .now) else { return nil }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: .now)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: predicate)], sortDescriptors: []
        )
        let samples = (try? await descriptor.result(for: store)) ?? []
        let asleep = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
        return SleepSchedule.typical(samples.filter { asleep.contains($0.value) }.map { DateInterval(start: $0.startDate, end: $0.endDate) })
    }
}

extension HealthService {
    /// Body weights of the last weeks, for the weight trend.
    public func weights(days: Int = 42) async -> [WeightPoint] {
        guard isAvailable, requested else { return [] }
        let start = Calendar.current.date(byAdding: .day, value: -days, to: .now) ?? .now
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(.bodyMass), predicate: HKQuery.predicateForSamples(withStart: start, end: .now))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        let samples = (try? await descriptor.result(for: store)) ?? []
        return samples.map { WeightPoint(date: $0.startDate, kg: $0.quantity.doubleValue(for: .gramUnit(with: .kilo))) }
    }
}
