import Foundation

public enum Pace: String, Codable, CaseIterable, Identifiable, Sendable {
    case gentle, steady, fast
    public var id: String { rawValue }
}

extension TrainingGoal {
    /// Only goals that change body weight have a pace.
    public var hasPace: Bool { self == .loseFat || self == .buildMuscle }
}

/// Daily calories and the weight change they lead to.
public struct EnergyPlan: Equatable, Sendable {
    /// Why the target is not what the chosen pace asks for.
    public enum Limit: Equatable, Sendable {
        /// The deficit stops at resting energy, 25% under maintenance, or the lowest safe intake.
        case floor
        /// No deficit under 18 or below BMI 18.5.
        case noDeficit
    }

    public let restingKcal: Double
    public let maintenanceKcal: Double
    public let targetKcal: Double
    /// Expected change per week at the target; negative when losing.
    public let weeklyChangeKg: Double
    public let limit: Limit?
    /// The target never goes under this.
    public let floorKcal: Double

    /// Energy in a kilogram of body weight change.
    static let kcalPerKg = 7_700.0

    public func weight(after weeks: Int, from weightKg: Double) -> Double {
        weightKg + weeklyChangeKg * Double(weeks)
    }

    public static func activityLevel(movement: Movement, trainingHoursPerWeek: Double) -> Double {
        1.2 + movement.activity + 0.025 * trainingHoursPerWeek
    }

    public static func make(
        body: BodyProfile, goal: TrainingGoal, pace: Pace, experience: Experience, movement: Movement, trainingHoursPerWeek: Double
    ) -> EnergyPlan {
        let resting = body.restingKcal
        let maintenance = resting * activityLevel(movement: movement, trainingHoursPerWeek: trainingHoursPerWeek)

        let floor = (max(resting, maintenance * 0.75, body.sex == .male ? 1_500 : 1_200) / 50).rounded(.up) * 50

        func plan(target: Double, weekly: Double, limit: Limit? = nil) -> EnergyPlan {
            EnergyPlan(restingKcal: resting, maintenanceKcal: maintenance, targetKcal: target, weeklyChangeKg: weekly, limit: limit, floorKcal: floor)
        }

        switch goal {
        case .getStronger, .stayFit:
            return plan(target: round50(maintenance), weekly: 0)

        case .buildMuscle:
            // Trained lifters gain slowly, so a large surplus would mostly add fat.
            let pace = experience == .experienced && pace == .fast ? .steady : pace
            let (surplus, weeklyShare) = switch pace {
            case .gentle: (0.05, 0.001)
            case .steady: (0.10, 0.0025)
            case .fast: (0.15, 0.005)
            }
            return plan(target: round50(maintenance * (1 + surplus)), weekly: body.weightKg * weeklyShare)

        case .loseFat:
            guard body.allowsDeficit else { return plan(target: round50(maintenance), weekly: 0, limit: .noDeficit) }
            let weeklyShare = switch pace {
            case .gentle: 0.0025
            case .steady: 0.005
            case .fast: 0.0075
            }
            let wanted = maintenance - body.weightKg * weeklyShare * kcalPerKg / 7
            // Rounding must not slip under the floor, and the floor must not pass maintenance.
            var target = max(round50(wanted), floor)
            target = min(target, round50(maintenance))
            let weekly = min(0, (target - maintenance) * 7 / kcalPerKg)
            return plan(target: target, weekly: weekly, limit: round50(wanted) < floor ? .floor : nil)
        }
    }

    /// The same plan after the two-week checks moved its calories. The planned pace stays the measure.
    public func tuned(by tuning: PlanTuning) -> EnergyPlan {
        let base = tuning.atMaintenance ? Self.round50(maintenanceKcal) : targetKcal
        return EnergyPlan(restingKcal: restingKcal, maintenanceKcal: maintenanceKcal, targetKcal: max(base + tuning.calories, floorKcal),
                          weeklyChangeKg: weeklyChangeKg, limit: limit, floorKcal: floorKcal)
    }

    /// Nearest 50 kcal. The small nudge keeps exact halves from falling down through floating point.
    static func round50(_ kcal: Double) -> Double { (kcal / 50 + 1e-6).rounded() * 50 }
}
