import DesignSystem
import Domain
import Integrations
import Persistence
import SwiftData
import SwiftUI

/// The set logger: one thumb, steppers and one large button in the bottom third.
struct ActiveWorkoutView: View {
    let routine: Routine
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(HealthService.self) private var health
    @Query private var allSets: [SetLog]
    @Query private var sessions: [WorkoutSession]
    @Query private var profiles: [Profile]

    @State private var session: WorkoutSession?
    @State private var index = 0
    @State private var weight: Double = 0
    @State private var reps = 8
    @State private var restEndsAt: Date?
    @State private var recordHit = 0
    @State private var logged = 0
    @State private var summary: [WorkoutChange]?
    /// How today differs from the plan, fixed when the workout opens.
    @State private var rules = SessionRules()
    /// The last set of an exercise whose weight is being found waits for one answer.
    @State private var asksFeel = false
    /// After the last planned set of an exercise with a known weight.
    @State private var asksRepsLeft = LaunchOptions.workout == "question"
    /// Exercises whose weight was found today; it is already set for next time.
    @State private var found: Set<String> = []

    private var items: [RoutineExercise] { routine.orderedItems }
    private var item: RoutineExercise? { items.indices.contains(index) ? items[index] : nil }

    var body: some View {
        NavigationStack {
            Group {
                if let summary {
                    FinishedView(routine: routine, changes: summary, holdsWeights: !rules.allowsIncrease, losesFat: profiles.first?.goal == .loseFat) { dismiss() }
                } else if let item, let exercise = item.exercise {
                    logger(item: item, exercise: exercise)
                }
            }
            .background(Theme.bg)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if summary == nil {
                    ToolbarItem(placement: .cancellationAction) {
                        Button { dismiss() } label: { Image(systemName: "xmark") }.accessibilityLabel("Close")
                    }
                    ToolbarItem(placement: .principal) {
                        Text(Content.text(routine.name)).font(.headline).foregroundStyle(Theme.ink)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Finish") { finish() }.fontWeight(.semibold)
                    }
                }
            }
        }
        .onAppear(perform: start)
        .sensoryFeedback(.success, trigger: logged)
        .sensoryFeedback(.impact(weight: .heavy), trigger: recordHit)
    }

    // MARK: Logger

    private func logger(item: RoutineExercise, exercise: Exercise) -> some View {
        let done = setsThisSession(exercise.key), planned = rules.sets(for: item)
        return VStack(alignment: .leading, spacing: Space.s4) {
            // Exercise pager
            HStack(spacing: Space.s1) {
                ForEach(items.indices, id: \.self) { i in
                    let key = items[i].exercise?.key ?? ""
                    let complete = setsThisSession(key).count >= rules.sets(for: items[i])
                    Capsule()
                        .fill(i == index ? Theme.train : complete ? Theme.train.opacity(0.5) : Theme.track)
                        .frame(height: 4)
                }
            }
            .padding(.top, Space.s2)

            VStack(alignment: .leading, spacing: 4) {
                Text("Exercise \(index + 1) of \(items.count)").font(.footnote.weight(.semibold)).foregroundStyle(Theme.train)
                Text(Content.text(exercise.name)).font(.title.bold()).foregroundStyle(Theme.ink)
                Text(plannedText(item, exercise))
                    .font(.subheadline).foregroundStyle(Theme.ink2)
            }

            // Set rings: one per planned set
            HStack(spacing: Space.s2) {
                ForEach(0..<max(planned, done.count), id: \.self) { i in
                    let set = done.indices.contains(i) ? done[i] : nil
                    VStack(spacing: 4) {
                        ZStack {
                            Circle().stroke(Theme.track, lineWidth: 3)
                            if set != nil {
                                Circle().fill(Theme.train)
                                Image(systemName: "checkmark").font(.footnote.bold()).foregroundStyle(Theme.onTint)
                            } else {
                                Text("\(i + 1)").font(.metric(13, weight: .semibold)).foregroundStyle(Theme.ink3)
                            }
                        }
                        .frame(width: 32, height: 32)
                        Text(set.map { "\($0.weightKg.formatted()) × \($0.reps)" } ?? " ")
                            .font(.caption.monospacedDigit()).foregroundStyle(Theme.ink2)
                    }
                }
            }
            .animation(.spring(duration: 0.4), value: done.count)

            if asksFeel {
                QuestionCard(question: String(localized: "How Did That Feel?"), answers: WeightFinder.Feel.allCases, text: { $0.text }, choose: { feel in
                    answer(feel, item: item, exercise: exercise)
                })
            } else if asksRepsLeft {
                QuestionCard(question: String(localized: "How Many More Could You Have Done?"), answers: RepsLeft.allCases, text: { $0.text }, choose: { left in
                    answer(left, exercise: exercise)
                })
            } else if done.isEmpty, index == 0, item.isMain, let weight = rules.weight(for: exercise) {
                WarmUpCard(steps: WarmUp.steps(for: weight, increment: exercise.incrementKg))
            } else if let restEndsAt {
                RestTimerCard(endsAt: restEndsAt) { self.restEndsAt = nil }
            }

            Spacer(minLength: 0)

            // Bottom third: steppers and one big button
            HStack(spacing: Space.s3) {
                ValueStepper(title: String(localized: "Weight"), value: weight.formatted(), unit: "kg",
                             minus: { weight = max(0, weight - max(exercise.incrementKg, 0.5)) },
                             plus: { weight += max(exercise.incrementKg, 0.5) })
                ValueStepper(title: String(localized: "Reps"), value: "\(reps)", unit: "",
                             minus: { reps = max(1, reps - 1) },
                             plus: { reps += 1 })
            }
            .sensoryFeedback(.selection, trigger: weight)
            .sensoryFeedback(.selection, trigger: reps)

            HStack(spacing: Space.s2) {
                if index > 0 {
                    Button { move(to: index - 1) } label: { Image(systemName: "chevron.left") }
                        .buttonStyle(.grayLarge).frame(width: 64)
                        .accessibilityLabel("Previous exercise")
                }
                Button(done.count >= planned ? String(localized: "Log Extra Set") : String(localized: "Log Set \(done.count + 1)")) {
                    logSet(item: item, exercise: exercise)
                }
                .buttonStyle(.filled(large: true))
                .disabled(isAsking)
                .opacity(isAsking ? 0.35 : 1)
                if index < items.count - 1 {
                    Button { move(to: index + 1) } label: { Image(systemName: "chevron.right") }
                        .buttonStyle(.grayLarge).frame(width: 64)
                        .accessibilityLabel("Next exercise")
                }
            }
        }
        .padding(.horizontal, Space.s4)
        .padding(.bottom, Space.s2)
    }

    private func plannedText(_ item: RoutineExercise, _ exercise: Exercise) -> String {
        if exercise.needsWeight { return String(localized: "Find your weight: \(WeightFinder.reps) reps, starting light") }
        let sets = rules.sets(for: item)
        let rest = "\(item.restSeconds / 60):\(String(format: "%02d", item.restSeconds % 60))"
        return "\(item.repText(sets: sets)) · \(String(localized: "Rest \(rest)", comment: "Rest between sets, minutes:seconds"))"
    }

    private var isAsking: Bool { asksFeel || asksRepsLeft }

    private func setsThisSession(_ key: String) -> [SetLog] {
        guard let session else { return [] }
        return session.sets.filter { $0.exerciseKey == key }.sorted { $0.loggedAt < $1.loggedAt }
    }

    // MARK: Actions

    private func start() {
        guard session == nil else { return }
        rules = TrainingLog(routines: [routine], sessions: sessions)
            .rules(on: .now, profile: profiles.first, sleepMinutes: health.sleepLastNightMinutes)
        let descriptor = FetchDescriptor<WorkoutSession>(predicate: #Predicate { $0.endedAt == nil && $0.manual == false })
        let open = (try? context.fetch(descriptor))?.first { Calendar.current.isDateInToday($0.startedAt) && $0.routineName == routine.name }
        if let open {
            session = open
            // Resume at the first exercise that is not complete.
            index = items.firstIndex { setsThisSession($0.exercise?.key ?? "").count < rules.sets(for: $0) } ?? 0
        } else {
            let s = WorkoutSession(routineName: routine.name)
            context.insert(s)
            session = s
        }
        loadDefaults()
    }

    private func move(to i: Int) {
        index = i
        restEndsAt = nil
        asksFeel = false
        asksRepsLeft = false
        loadDefaults()
    }

    private func loadDefaults() {
        guard let item, let exercise = item.exercise else { return }
        let last = setsThisSession(exercise.key).last
        if exercise.needsWeight {
            weight = last?.weightKg ?? ExerciseLibrary.byKey(exercise.key)?.firstWeightKg ?? 0
            reps = WeightFinder.reps
            return
        }
        weight = last?.weightKg ?? rules.weight(for: exercise) ?? 0
        reps = last?.reps ?? item.repHigh
    }

    private func logSet(item: RoutineExercise, exercise: Exercise) {
        guard let session else { return }
        let previous = allSets.filter { $0.exerciseKey == exercise.key }.map { Progression.LoggedSet(weightKg: $0.weightKg, reps: $0.reps) }
        let log = SetLog(exerciseKey: exercise.key, weightKg: weight, reps: reps)
        context.insert(log)
        log.session = session
        logged += 1
        if Progression.isRecord(.init(weightKg: weight, reps: reps), previous: previous) { recordHit += 1 }
        restEndsAt = .now.addingTimeInterval(Double(item.restSeconds))
        if exercise.needsWeight {
            withAnimation(.snappy) { asksFeel = true }
            return
        }
        let asks = exercise.workingWeightKg != nil && !found.contains(exercise.key) && !rules.isLighterWeek
        if asks, setsThisSession(exercise.key).count == rules.sets(for: item) {
            withAnimation(.snappy) { asksRepsLeft = true }
            return
        }
        moveOnIfDone(item: item, exercise: exercise)
    }

    /// Keeps the answer with the last set and goes on.
    private func answer(_ left: RepsLeft, exercise: Exercise) {
        setsThisSession(exercise.key).last?.rpe = left.rpe
        withAnimation(.snappy) { asksRepsLeft = false }
        guard index < items.count - 1 else { return }
        index += 1
        loadDefaults()
    }

    /// Takes the answer after a search set: another set, or the working weight.
    private func answer(_ feel: WeightFinder.Feel, item: RoutineExercise, exercise: Exercise) {
        let step = WeightFinder.next(after: weight, feel: feel, set: setsThisSession(exercise.key).count, increment: exercise.incrementKg)
        withAnimation(.snappy) {
            asksFeel = false
            weight = step.weightKg
        }
        guard step.found else { return }
        exercise.workingWeightKg = step.weightKg
        found.insert(exercise.key)
        reps = item.repLow
        moveOnIfDone(item: item, exercise: exercise)
    }

    /// Goes to the next exercise when the planned sets are done.
    private func moveOnIfDone(item: RoutineExercise, exercise: Exercise) {
        if setsThisSession(exercise.key).count >= rules.sets(for: item), index < items.count - 1 {
            index += 1
            loadDefaults()
        }
    }

    private func finish() {
        guard let session else { dismiss(); return }
        if session.sets.isEmpty {
            context.delete(session)
            dismiss()
            return
        }
        let changes = (try? WorkoutFinisher.finish(session, routine: routine, rules: rules, found: found, in: context)) ?? []
        withAnimation(.snappy) { summary = changes }
    }
}

/// One question between sets, with three answers.
private struct QuestionCard<Answer: Identifiable>: View {
    let question: String
    let answers: [Answer]
    let text: (Answer) -> (title: String, detail: String?)
    let choose: (Answer) -> Void

    var body: some View {
        Card {
            Overline(question)
            HStack(spacing: Space.s2) {
                ForEach(answers) { answer in
                    let label = text(answer)
                    Button { choose(answer) } label: {
                        VStack(spacing: 2) {
                            Text(label.title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                            if let detail = label.detail { Text(detail).font(.caption).foregroundStyle(Theme.ink2) }
                        }
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Theme.fill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// Light sets before the first heavy lift.
private struct WarmUpCard: View {
    let steps: [WarmUp.Step]

    var body: some View {
        Card {
            Overline(String(localized: "Warm Up First"))
            HStack(spacing: Space.s4) {
                ForEach(steps, id: \.weightKg) { step in
                    Text("\(step.weightKg.formatted()) kg × \(step.reps)").font(.subheadline.monospacedDigit()).foregroundStyle(Theme.ink)
                }
            }
            Text("Light and easy. These sets are not logged.").font(.footnote).foregroundStyle(Theme.ink2)
        }
    }
}

private extension WeightFinder.Feel {
    var text: (title: String, detail: String?) {
        switch self {
        case .easy: (String(localized: "Easy"), String(localized: "5+ reps left"))
        case .good: (String(localized: "Good"), String(localized: "2 to 4 left"))
        case .hard: (String(localized: "Hard"), String(localized: "1 or none left"))
        }
    }
}

private extension RepsLeft {
    var text: (title: String, detail: String?) {
        switch self {
        case .none: (String(localized: "None", comment: "No more reps were possible"), nil)
        case .oneOrTwo: (String(localized: "1 to 2"), nil)
        case .threeOrMore: (String(localized: "3 or More"), nil)
        }
    }
}

struct ValueStepper: View {
    let title: String
    let value: String
    let unit: String
    let minus: () -> Void
    let plus: () -> Void

    var body: some View {
        VStack(spacing: Space.s2) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink2)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.metricLG).foregroundStyle(Theme.ink).contentTransition(.numericText())
                if !unit.isEmpty { Text(unit).font(.subheadline).foregroundStyle(Theme.ink2) }
            }
            HStack(spacing: 0) {
                Button(action: minus) { Image(systemName: "minus").frame(maxWidth: .infinity, minHeight: Space.tapMin) }
                    .accessibilityLabel(String(localized: "\(title), less"))
                Rectangle().fill(Theme.line).frame(width: 0.5, height: 20)
                Button(action: plus) { Image(systemName: "plus").frame(maxWidth: .infinity, minHeight: Space.tapMin) }
                    .accessibilityLabel(String(localized: "\(title), more"))
            }
            .font(.body.weight(.semibold))
            .foregroundStyle(Theme.ink)
            .background(Theme.fill, in: Capsule())
        }
        .padding(Space.s3)
        .frame(maxWidth: .infinity)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .animation(.snappy, value: value)
    }
}

struct RestTimerCard: View {
    let endsAt: Date
    let skip: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = max(0, Int(endsAt.timeIntervalSince(context.date).rounded(.up)))
            Card {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Overline(left > 0 ? String(localized: "Rest") : String(localized: "Ready"), color: Theme.train)
                        Text("\(left / 60):\(String(format: "%02d", left % 60))")
                            .font(.metricLG).foregroundStyle(Theme.ink).contentTransition(.numericText(countsDown: true))
                    }
                    Spacer()
                    Button(left > 0 ? String(localized: "Skip") : String(localized: "Dismiss"), action: skip)
                        .buttonStyle(.gray).frame(width: 100)
                }
            }
            .sensoryFeedback(.warning, trigger: left == 0)
        }
    }
}

struct FinishedView: View {
    let routine: Routine
    let changes: [WorkoutChange]
    /// A lighter week or a short night: no weight was meant to move.
    let holdsWeights: Bool
    let losesFat: Bool
    let done: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s4) {
            Spacer()
            Image(systemName: "checkmark.seal.fill").font(.system(size: 56)).foregroundStyle(Theme.train)
                .symbolEffect(.bounce, options: .nonRepeating)
            Text("\(Content.text(routine.name)) Done").font(.largeTitle.bold()).foregroundStyle(Theme.ink)
            if changes.isEmpty {
                Text(steadyText).font(.body).foregroundStyle(Theme.ink2)
            } else {
                VStack(alignment: .leading, spacing: Space.s2) {
                    ForEach(changes.indices, id: \.self) { i in
                        let line = line(changes[i])
                        Label(line.text, systemImage: line.symbol).font(.body).foregroundStyle(Theme.ink)
                            .symbolRenderingMode(.hierarchical)
                    }
                }
            }
            Spacer()
            Button("Done", action: done).buttonStyle(.filled(large: true))
        }
        .padding(Space.s4)
    }

    private var steadyText: String {
        if holdsWeights { return String(localized: "Weights stay the same, as planned for today.") }
        if losesFat { return String(localized: "Your weights held. While you lose fat, that is success.") }
        return String(localized: "Weights stay the same next time. Hit the top of each rep range to move up.")
    }

    private func line(_ change: WorkoutChange) -> (text: String, symbol: String) {
        switch change {
        case let .found(name, kg): (String(localized: "\(Content.text(name)): your weight is \(kg.formatted()) kg"), "checkmark.circle.fill")
        case let .up(name, kg): (String(localized: "\(Content.text(name)): next time \(kg.formatted()) kg"), "arrow.up.circle.fill")
        case let .stalled(name, kg):
            (String(localized: "\(Content.text(name)): back to \(kg.formatted()) kg to build up again"), "arrow.counterclockwise.circle.fill")
        case let .moreSets(muscles):
            (String(localized: "More sets from now on: \(muscles.map(\.localizedTitle).formatted(.list(type: .and)))"), "plus.circle.fill")
        }
    }
}
