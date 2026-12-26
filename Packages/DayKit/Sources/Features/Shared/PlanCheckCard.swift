import DesignSystem
import Domain
import SwiftUI

/// One proposal from the two-week check, with its reason. Nothing changes without a tap.
struct PlanCheckCard: View {
    let proposal: PlanCheck.Proposal
    let targetKcal: Double
    let answer: (Bool) -> Void
    let startGoal: (TrainingGoal) -> Void
    let weighIn: () -> Void

    var body: some View {
        let text = text
        Card {
            HStack(spacing: 6) {
                SignalDot()
                Overline(text.overline)
            }
            Text(text.title).font(.title3.weight(.semibold)).foregroundStyle(Theme.ink)
            Text(text.reason).font(.subheadline).foregroundStyle(Theme.ink2)
            actions
        }
    }

    @ViewBuilder private var actions: some View {
        switch proposal {
        case .goalReached:
            VStack(spacing: Space.s2) {
                Button("Build Muscle") { startGoal(.buildMuscle) }.buttonStyle(.filled())
                HStack(spacing: Space.s2) {
                    Button("Stay Fit") { startGoal(.stayFit) }.buttonStyle(.gray)
                    Button("Keep Losing") { startGoal(.loseFat) }.buttonStyle(.gray)
                }
            }
        case .onPace, .holdNumbers, .waitForGain:
            Button("Got It") { answer(true) }.buttonStyle(.gray)
        case .needsWeighIns:
            pair("Add Weigh-In", weighIn)
        case .newWeight:
            pair("Update Targets") { answer(true) }
        case .maintenanceBreak:
            pair("Take the Break") { answer(true) }
        case let .calories(change, _, _):
            pair("Change to \(Int(targetKcal + change).formatted()) kcal") { answer(true) }
        case let .moreSteps(steps):
            pair("Add \(steps.formatted()) Steps") { answer(true) }
        }
    }

    private func pair(_ title: LocalizedStringKey, _ action: @escaping () -> Void) -> some View {
        HStack(spacing: Space.s2) {
            Button(title, action: action).buttonStyle(.filled())
            Button("Not Now") { answer(false) }.buttonStyle(GrayButtonStyle()).fixedSize(horizontal: true, vertical: false)
        }
    }

    private var text: (overline: String, title: String, reason: String) {
        let check = String(localized: "Two-Week Check")
        switch proposal {
        case let .goalReached(weight):
            return (String(localized: "Goal Reached"), String(localized: "You Are at \(Measure.weight(weight))"),
                    String(localized: "Time to stop eating less, or to set the next 12 weeks. What comes next?"))
        case let .newWeight(weight):
            return (String(localized: "Your Weight Changed"), String(localized: "Update Your Targets?"),
                    String(localized: "Your 7-day average is \(Measure.weight(weight)). Calories and protein should follow it."))
        case .maintenanceBreak:
            return (String(localized: "Time for a Break"), String(localized: "Eat at Maintenance for Two Weeks?"),
                    String(localized: "Long stretches of eating less get harder. A break makes the rest easier to keep."))
        case .needsWeighIns:
            return (check, String(localized: "Not Enough Weigh-Ins"),
                    String(localized: "The check needs four in two weeks. Until then your numbers stay as they are."))
        case let .onPace(weekly):
            return (check, String(localized: "On Pace"), String(localized: "\(weeklyText(weekly)). Nothing to change."))
        case let .moreSteps(steps):
            return (check, String(localized: "Walk a Little More?"),
                    String(localized: "You lose slower than planned, and your calories should not go lower. \(steps.formatted()) steps a day help instead."))
        case let .holdNumbers(days):
            return (check, String(localized: "Keep the Same Numbers"),
                    String(localized: "You lose slower than planned, with protein on target on \(days) of 14 days. Try an easier week: one simple protein meal you can repeat."))
        case .waitForGain:
            return (check, String(localized: "No Gain Yet"),
                    String(localized: "Your weight held for two weeks. If the next check says the same, a little more food is the fix."))
        case let .calories(change, reason, weekly):
            let amount = Int(abs(change))
            let title = change < 0 ? String(localized: "Eat \(amount) kcal Less a Day?") : String(localized: "Eat \(amount) kcal More a Day?")
            let why = switch reason {
            case .tooSlow: String(localized: "That is slower than planned.")
            case .tooFast: String(localized: "That is fast enough to cost muscle.")
            case .gainingTooFast: String(localized: "Faster than muscle grows, so some of it is fat.")
            case .noGain: String(localized: "Two checks without a gain.")
            }
            return (check, title, "\(weeklyText(weekly)). \(why)")
        }
    }

    private func weeklyText(_ kg: Double) -> String {
        if abs(kg) < 0.05 { return String(localized: "Your weight is holding") }
        return kg < 0
            ? String(localized: "You lose about \(Measure.weeklyChange(kg)) a week")
            : String(localized: "You gain about \(Measure.weeklyChange(kg)) a week")
    }
}

/// Asks for a morning weight a few times a week.
struct WeighInCard: View {
    let last: Double?
    let add: () -> Void

    var body: some View {
        Button(action: add) {
            HStack(spacing: Space.s3) {
                Image(systemName: "scalemass").font(.system(size: 18, weight: .semibold)).foregroundStyle(Theme.ink)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Weigh In This Morning").font(.body.weight(.semibold)).foregroundStyle(Theme.ink)
                    Text(last.map { String(localized: "Last time \(Measure.weight($0))") } ?? String(localized: "Three mornings a week are enough"))
                        .font(.footnote).foregroundStyle(Theme.ink2)
                }
                Spacer()
                Image(systemName: "plus").font(.body.weight(.semibold)).foregroundStyle(Theme.ink2)
            }
            .padding(.horizontal, Space.s4)
            .frame(minHeight: Space.row2)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
