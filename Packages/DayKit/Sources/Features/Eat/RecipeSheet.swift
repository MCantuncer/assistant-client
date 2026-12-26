import DesignSystem
import Domain
import Persistence
import SwiftUI

/// One card for every meal: what it does for the day, what goes in, and how to make it.
/// A step is a short name with small tags for the amount, the heat and a timer to tap.
struct RecipeSheet: View {
    let meal: PlannedMeal
    let idea: MealIdea
    let isLogged: Bool
    /// Protein logged today in the other meals.
    let proteinBefore: Double
    let proteinGoal: Double
    let logMeal: () -> Void

    @Environment(\.dismiss) private var dismiss
    private var cooking = Cooking.shared
    private let language = MealIdea.language

    init(
        meal: PlannedMeal, idea: MealIdea, isLogged: Bool, proteinBefore: Double, proteinGoal: Double,
        logMeal: @escaping () -> Void
    ) {
        self.meal = meal
        self.idea = idea
        self.isLogged = isLogged
        self.proteinBefore = proteinBefore
        self.proteinGoal = proteinGoal
        self.logMeal = logMeal
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    DishPicture(key: idea.key, foods: idea.portions.map(\.food.key))
                    header.padding(.top, Space.s4)
                    hero.padding(.top, Space.s4)
                    ingredients.padding(.top, Space.s5)
                    steps(now: timeline.date).padding(.top, Space.s6)
                }
                .padding(.horizontal, Space.s4)
                .padding(.top, Space.s5)
                .padding(.bottom, Space.s4)
            }
            .onChange(of: timeline.date) { _, now in cooking.finishTimers(now: now) }
        }
        .scrollIndicators(.hidden)
        .background(Theme.bg)
        .safeAreaInset(edge: .bottom) { actions }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.success, trigger: doneCount)
        .sensoryFeedback(.impact, trigger: cooking.day.flipped)
    }

    // MARK: Header

    private var stepIDs: [String] { idea.steps.indices.map { stepID($0) } }
    private var doneCount: Int { stepIDs.filter(cooking.isDone).count }
    private var current: Int? { idea.steps.indices.first { !cooking.isDone(stepID($0)) } }
    private var isCooking: Bool { !isLogged && doneCount > 0 && current != nil }

    private func stepID(_ index: Int) -> String { Self.stepID(index, of: idea, meal: meal.name) }

    static func stepID(_ index: Int, of idea: MealIdea, meal: String) -> String {
        Cooking.id(meal, "\(idea.key).\(index)\(idea.steps[index].perSide ? Cooking.twoSides : "")")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 7) {
                if isCooking { SignalDot() }
                Text(overline.localizedUppercase).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink2)
            }
            Text(idea.shownTitle).font(.title2.bold()).foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.horizontal, 4)
    }

    private var overline: String {
        if isCooking, let current { return String(localized: "Cooking · Step \(current + 1) of \(idea.steps.count)") }
        return "\(Content.text(meal.name)) · \(Clock.timeText(meal.time))"
    }

    // MARK: What it does for the day

    private var protein: Double { idea.proteinG.rounded() }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .lastTextBaseline, spacing: 4) {
                Text(verbatim: "\(Int(protein))").font(.metricLG).foregroundStyle(Theme.ink)
                Text("g protein").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink2)
                Spacer(minLength: Space.s2)
                Text("\(Int((idea.kcal / 10).rounded() * 10)) kcal · \(idea.minutes) min").font(.footnote).foregroundStyle(Theme.ink2)
            }
            if proteinGoal > 0 {
                DayBar(before: proteinBefore / proteinGoal, this: protein / proteinGoal, earned: isLogged)
                Text(lead).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink)
            }
        }
        .padding(.horizontal, 4)
        .accessibilityElement(children: .combine)
    }

    private var lead: String {
        let after = Int(proteinBefore + protein)
        let goal = Int(proteinGoal)
        if isLogged { return String(localized: "\(after) of \(goal) g so far today") }
        if proteinBefore >= proteinGoal * 0.98 { return String(localized: "Protein goal already reached today") }
        if proteinBefore < 1 { return String(localized: "Starts your day at \(after) of \(goal) g") }
        if Double(after) >= proteinGoal * 0.98 { return String(localized: "Closes your protein for today") }
        return String(localized: "Takes you to \(after) of \(goal) g today")
    }

    // MARK: Ingredients

    private var ingredients: some View {
        ScrollView(.horizontal) {
            HStack(spacing: Space.s2) {
                ForEach(idea.portions, id: \.food.key) { portion in
                    let id = Cooking.id(meal.name, "\(idea.key).\(portion.food.key)")
                    Button { cooking.toggleGathered(id) } label: {
                        IngredientTile(portion: portion, language: language, gathered: cooking.isGathered(id))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Space.s4)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -Space.s4)
        .sensoryFeedback(.selection, trigger: cooking.day.gathered)
    }

    // MARK: Steps

    private func steps(now: Date) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(idea.steps.enumerated()), id: \.offset) { index, step in
                let id = stepID(index)
                StepRow(
                    number: index + 1, step: step, amounts: idea.amounts(in: step, language), language: language,
                    state: cooking.isDone(id) ? .done : (index == current && doneCount > 0 ? .now : .ahead),
                    showsCue: index == current, isLast: index == idea.steps.count - 1,
                    timer: cooking.timer(id), flipped: cooking.isFlipped(id), now: now,
                    toggle: { cooking.toggleDone(id) },
                    tapTimer: {
                        guard let seconds = step.seconds else { return }
                        cooking.tapTimer(id, seconds: seconds, title: step.title(language), body: idea.shownTitle)
                    }
                )
            }
        }
        .padding(.horizontal, 4)
    }

    // MARK: Actions

    private var actions: some View {
        HStack(spacing: Space.s2) {
            if isLogged {
                CheckCircle(done: true)
                Text("Logged").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink2)
                Spacer()
            } else {
                Spacer(minLength: 0)
                Button {
                    logMeal()
                    dismiss()
                } label: {
                    Text("Log Meal").padding(.horizontal, 26)
                }
                .buttonStyle(.filled())
                .fixedSize()
                Button("Swap Dish") { cooking.swap(meal.name) }
                    .buttonStyle(.gray)
                    .fixedSize()
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, Space.s4)
        .padding(.top, Space.s3)
        .padding(.bottom, Space.s2)
        .background(Theme.bg)
    }
}

/// The day's protein: what was eaten before in a quiet accent, this meal in the full one.
private struct DayBar: View {
    let before: Double
    let this: Double
    /// The meal is logged, so it is part of what was eaten.
    let earned: Bool

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let first = min(max(before, 0), 1) * width
            let second = min(max(this, 0), 1 - min(max(before, 0), 1)) * width
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                HStack(spacing: first > 0 && second > 0 ? 2 : 0) {
                    Rectangle().fill(Theme.accent.opacity(0.4)).frame(width: first)
                    Rectangle().fill(Theme.accent.opacity(earned ? 0.4 : 1)).frame(width: second)
                }
            }
            .clipShape(Capsule())
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

private struct IngredientTile: View {
    let portion: MealIdea.Portion
    let language: Language
    let gathered: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(verbatim: portion.amount.number).font(.metric(19)).foregroundStyle(Theme.ink)
                Text(verbatim: portion.amount.unit).font(.caption.weight(.semibold)).foregroundStyle(Theme.ink2)
                Spacer(minLength: Space.s2)
                if gathered {
                    Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.accent)
                }
            }
            Text(verbatim: portion.name(language)).font(.caption).foregroundStyle(gathered ? Theme.ink2 : Theme.ink)
            Text(verbatim: portion.measure(language) ?? " ").font(.caption2).foregroundStyle(Theme.ink2)
        }
        .lineLimit(1)
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .frame(minWidth: 84, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(gathered ? .isSelected : [])
    }
}

private struct StepRow: View {
    enum Phase { case done, now, ahead }

    let number: Int
    let step: MealIdea.Step
    let amounts: [String]
    let language: Language
    let state: Phase
    let showsCue: Bool
    let isLast: Bool
    let timer: Cooking.TimerState
    let flipped: Bool
    let now: Date
    let toggle: () -> Void
    let tapTimer: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Space.s3) {
            Button(action: toggle) { node }
                .buttonStyle(.plain)
                .accessibilityLabel(state == .done ? Text("Step \(number), done") : Text("Step \(number)"))
            VStack(alignment: .leading, spacing: Space.s2) {
                Text(verbatim: step.title(language))
                    .font(.body.weight(state == .done ? .regular : .semibold))
                    .foregroundStyle(state == .done ? Theme.ink3 : Theme.ink)
                    .padding(.top, 3)
                if state != .done {
                    FlowLayout(spacing: 6) {
                        ForEach(amounts, id: \.self) { Tag(text: $0) }
                        if let heat = step.heat { Tag(text: heat.words(language), symbol: "flame") }
                        ForEach(step.tags, id: \.en) { Tag(text: $0(language)) }
                        if step.seconds != nil { timerChip }
                    }
                    if showsCue, let cue = step.cue {
                        Text(verbatim: cue(language)).font(.footnote).foregroundStyle(Theme.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.bottom, isLast ? 0 : 18)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(alignment: .topLeading) {
            if !isLast {
                Rectangle().fill(Theme.line).frame(width: 1.5).padding(.top, 28).padding(.leading, 13.25)
            }
        }
    }

    private var node: some View {
        ZStack {
            switch state {
            case .done:
                Circle().fill(Theme.emberWash)
                Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.accent)
            case .now:
                Circle().fill(Theme.accent)
                Text(verbatim: "\(number)").font(.footnote.weight(.semibold)).foregroundStyle(Theme.onEmber)
            case .ahead:
                Circle().fill(Theme.fill)
                Text(verbatim: "\(number)").font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink2)
            }
        }
        .frame(width: 28, height: 28)
        .contentShape(Rectangle().inset(by: -8))
    }

    @ViewBuilder private var timerChip: some View {
        Button(action: tapTimer) {
            HStack(spacing: 5) {
                switch timer {
                case .idle:
                    Image(systemName: "play.fill").font(.system(size: 9))
                    Text(verbatim: idleText)
                case let .running(until):
                    SignalDot()
                    Text(verbatim: Self.clock(until.timeIntervalSince(now))).monospacedDigit()
                case let .paused(left):
                    Image(systemName: "pause.fill").font(.system(size: 9))
                    Text(verbatim: Self.clock(left)).monospacedDigit()
                }
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(timer == .idle ? Theme.onInk : Theme.ink)
            .padding(.horizontal, 11)
            .frame(height: 30)
            .background(timer == .idle ? Theme.ink : Theme.fill, in: Capsule())
            .contentShape(Capsule().inset(by: -7))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Timer, \(idleText)"))
    }

    private var idleText: String {
        let minutes = (Double(step.seconds ?? 0) / 60).formatted(.number.precision(.fractionLength(0...1)))
        if step.perSide { return flipped ? String(localized: "Other side · \(minutes) min") : String(localized: "\(minutes) min a side") }
        return String(localized: "\(minutes) min")
    }

    private static func clock(_ seconds: Double) -> String {
        let left = max(Int(seconds.rounded(.up)), 0)
        return "\(left / 60):" + String(format: "%02d", left % 60)
    }
}

private struct Tag: View {
    let text: String
    var symbol: String?

    var body: some View {
        HStack(spacing: 5) {
            if let symbol { Image(systemName: symbol).font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.ink2) }
            Text(verbatim: text)
        }
        .font(.footnote)
        .foregroundStyle(Theme.ink)
        .lineLimit(1)
        .padding(.horizontal, 11)
        .frame(height: 30)
        .background(Theme.fill, in: Capsule())
    }
}

/// Lays chips out in rows, wrapping when a row is full.
private struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = place(subviews, in: proposal.width ?? .infinity)
        return CGSize(width: proposal.width ?? rows.width, height: rows.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = place(subviews, in: bounds.width)
        for (subview, point) in zip(subviews, rows.points) {
            subview.place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), proposal: .unspecified)
        }
    }

    private func place(_ subviews: Subviews, in width: CGFloat) -> (points: [CGPoint], width: CGFloat, height: CGFloat) {
        var points: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            points.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return (points, widest, y + rowHeight)
    }
}
