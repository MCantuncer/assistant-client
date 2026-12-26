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

    private func pair(_ title: String, _ action: @escaping () -> Void) -> some View {
        HStack(spacing: Space.s2) {
            Button(title, action: action).buttonStyle(.filled())
            Button("Not Now") { answer(false) }.buttonStyle(GrayButtonStyle()).fixedSize(horizontal: true, vertical: false)
        }
    }

    private var text: (overline: String, title: String, reason: String) {
        let check = "Two-Week Check"
        switch proposal {
        case let .goalReached(weight):
            return ("Goal Reached", "You Are at \(Measure.weight(weight))", "Time to stop eating less, or to set the next 12 weeks. What comes next?")
        case let .newWeight(weight):
            return ("Your Weight Changed", "Update Your Targets?", "Your 7-day average is \(Measure.weight(weight)). Calories and protein should follow it.")
        case .maintenanceBreak:
            return ("Time for a Break", "Eat at Maintenance for Two Weeks?", "Long stretches of eating less get harder. A break makes the rest easier to keep.")
        case .needsWeighIns:
            return (check, "Not Enough Weigh-Ins", "The check needs four in two weeks. Until then your numbers stay as they are.")
        case let .onPace(weekly):
            return (check, "On Pace", "\(weeklyText(weekly)). Nothing to change.")
        case let .moreSteps(steps):
            return (check, "Walk a Little More?", "You lose slower than planned, and your calories should not go lower. \(steps.formatted()) steps a day help instead.")
        case let .holdNumbers(days):
            return (check, "Keep the Same Numbers",
                    "You lose slower than planned, with protein on target on \(days) of 14 days. Try an easier week: one simple protein meal you can repeat.")
        case .waitForGain:
            return (check, "No Gain Yet", "Your weight held for two weeks. If the next check says the same, a little more food is the fix.")
        case let .calories(change, reason, weekly):
            let amount = "\(Int(abs(change))) kcal"
            let title = change < 0 ? "Eat \(amount) Less a Day?" : "Eat \(amount) More a Day?"
            let why = switch reason {
            case .tooSlow: "That is slower than planned."
            case .tooFast: "That is fast enough to cost muscle."
            case .gainingTooFast: "Faster than muscle grows, so some of it is fat."
            case .noGain: "Two checks without a gain."
            }
            return (check, title, "\(weeklyText(weekly)). \(why)")
        }
    }

    private func weeklyText(_ kg: Double) -> String {
        if abs(kg) < 0.05 { return "Your weight is holding" }
        return "You \(kg < 0 ? "lose" : "gain") about \(Measure.weeklyChange(kg)) a week"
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
                    Text(last.map { "Last time \(Measure.weight($0))" } ?? "Three mornings a week are enough")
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
