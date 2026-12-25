import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

/// The set logger: one thumb, steppers and one large button in the bottom third.
struct ActiveWorkoutView: View {
    let routine: Routine
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var allSets: [SetLog]

    @State private var session: WorkoutSession?
    @State private var index = 0
    @State private var weight: Double = 0
    @State private var reps = 8
    @State private var restEndsAt: Date?
    @State private var recordHit = 0
    @State private var logged = 0
    @State private var summary: [String]?
    /// The last set of an exercise whose weight is being found waits for one answer.
    @State private var asksFeel = false
    /// Exercises whose weight was found today; it is already set for next time.
    @State private var found: Set<String> = []

    private var items: [RoutineExercise] { routine.orderedItems }
    private var item: RoutineExercise? { items.indices.contains(index) ? items[index] : nil }

    var body: some View {
        NavigationStack {
            Group {
                if let summary {
                    FinishedView(routine: routine, lines: summary) { dismiss() }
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
                        Text(routine.name).font(.headline).foregroundStyle(Theme.ink)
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
        let done = setsThisSession(exercise.key)
        return VStack(alignment: .leading, spacing: Space.s4) {
            // Exercise pager
            HStack(spacing: Space.s1) {
                ForEach(items.indices, id: \.self) { i in
                    let key = items[i].exercise?.key ?? ""
                    let complete = setsThisSession(key).count >= items[i].sets
                    Capsule()
                        .fill(i == index ? Theme.train : complete ? Theme.train.opacity(0.5) : Theme.track)
                        .frame(height: 4)
                }
            }
            .padding(.top, Space.s2)

            VStack(alignment: .leading, spacing: 4) {
                Text("Exercise \(index + 1) of \(items.count)").font(.footnote.weight(.semibold)).foregroundStyle(Theme.train)
                Text(exercise.name).font(.title.bold()).foregroundStyle(Theme.ink)
                Text(plannedText(item, exercise))
                    .font(.subheadline).foregroundStyle(Theme.ink2)
            }

            // Set rings: one per planned set
            HStack(spacing: Space.s2) {
                ForEach(0..<max(item.sets, done.count), id: \.self) { i in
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
                FeelCard { feel in answer(feel, item: item, exercise: exercise) }
            } else if let restEndsAt {
                RestTimerCard(endsAt: restEndsAt) { self.restEndsAt = nil }
            }

            Spacer(minLength: 0)

            // Bottom third: steppers and one big button
            HStack(spacing: Space.s3) {
                ValueStepper(title: "Weight", value: weight.formatted(), unit: "kg",
                             minus: { weight = max(0, weight - max(exercise.incrementKg, 0.5)) },
                             plus: { weight += max(exercise.incrementKg, 0.5) })
                ValueStepper(title: "Reps", value: "\(reps)", unit: "",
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
                Button(done.count >= item.sets ? "Log Extra Set" : "Log Set \(done.count + 1)") {
                    logSet(item: item, exercise: exercise)
                }
                .buttonStyle(.filled(large: true))
                .disabled(asksFeel)
                .opacity(asksFeel ? 0.35 : 1)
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
        if exercise.needsWeight { return "Find your weight: \(WeightFinder.reps) reps, starting light" }
        return "\(item.repText) · Rest \(item.restSeconds / 60):\(String(format: "%02d", item.restSeconds % 60))"
    }

    private func setsThisSession(_ key: String) -> [SetLog] {
        guard let session else { return [] }
        return session.sets.filter { $0.exerciseKey == key }.sorted { $0.loggedAt < $1.loggedAt }
    }

    // MARK: Actions

    private func start() {
        guard session == nil else { return }
        let descriptor = FetchDescriptor<WorkoutSession>(predicate: #Predicate { $0.endedAt == nil && $0.manual == false })
        let open = (try? context.fetch(descriptor))?.first { Calendar.current.isDateInToday($0.startedAt) && $0.routineName == routine.name }
        if let open {
            session = open
            // Resume at the first exercise that is not complete.
            index = items.firstIndex { setsThisSession($0.exercise?.key ?? "").count < $0.sets } ?? 0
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
        weight = last?.weightKg ?? exercise.workingWeightKg ?? 0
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
        moveOnIfDone(item: item, exercise: exercise)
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
        if setsThisSession(exercise.key).count >= item.sets, index < items.count - 1 {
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
        session.endedAt = .now
        var lines: [String] = []
        for item in items {
            guard let exercise = item.exercise else { continue }
            let done = setsThisSession(exercise.key).map { Progression.LoggedSet(weightKg: $0.weightKg, reps: $0.reps) }
            guard !done.isEmpty else { continue }
            if found.contains(exercise.key), let weight = exercise.workingWeightKg {
                lines.append("\(exercise.name): your weight is \(weight.formatted()) kg")
                continue
            }
            if let top = Progression.topWeight(done), top > (exercise.workingWeightKg ?? 0), exercise.workingWeightKg != nil {
                exercise.workingWeightKg = top
            }
            if let next = Progression.nextWorkingWeight(current: exercise.workingWeightKg, increment: exercise.incrementKg,
                                                        plannedSets: item.sets, repHigh: item.repHigh, logged: done) {
                exercise.workingWeightKg = next
                lines.append("\(exercise.name): next time \(next.formatted()) kg")
            }
        }
        withAnimation(.snappy) { summary = lines }
    }
}

/// The one question of "Find Your Weight".
private struct FeelCard: View {
    let choose: (WeightFinder.Feel) -> Void

    var body: some View {
        Card {
            Overline("How Did That Feel?")
            HStack(spacing: Space.s2) {
                ForEach(WeightFinder.Feel.allCases) { feel in
                    Button { choose(feel) } label: {
                        VStack(spacing: 2) {
                            Text(title(feel)).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                            Text(detail(feel)).font(.caption).foregroundStyle(Theme.ink2)
                        }
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Theme.fill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func title(_ feel: WeightFinder.Feel) -> String {
        switch feel {
        case .easy: "Easy"
        case .good: "Good"
        case .hard: "Hard"
        }
    }

    private func detail(_ feel: WeightFinder.Feel) -> String {
        switch feel {
        case .easy: "5+ reps left"
        case .good: "2 to 4 left"
        case .hard: "1 or none left"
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
                    .accessibilityLabel("Less \(title.lowercased())")
                Rectangle().fill(Theme.line).frame(width: 0.5, height: 20)
                Button(action: plus) { Image(systemName: "plus").frame(maxWidth: .infinity, minHeight: Space.tapMin) }
                    .accessibilityLabel("More \(title.lowercased())")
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
                        Overline(left > 0 ? "Rest" : "Ready", color: Theme.train)
                        Text("\(left / 60):\(String(format: "%02d", left % 60))")
                            .font(.metricLG).foregroundStyle(Theme.ink).contentTransition(.numericText(countsDown: true))
                    }
                    Spacer()
                    Button(left > 0 ? "Skip" : "Dismiss", action: skip)
                        .buttonStyle(.gray).frame(width: 100)
                }
            }
            .sensoryFeedback(.warning, trigger: left == 0)
        }
    }
}

struct FinishedView: View {
    let routine: Routine
    let lines: [String]
    let done: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s4) {
            Spacer()
            Image(systemName: "checkmark.seal.fill").font(.system(size: 56)).foregroundStyle(Theme.train)
                .symbolEffect(.bounce, options: .nonRepeating)
            Text("\(routine.name) Done").font(.largeTitle.bold()).foregroundStyle(Theme.ink)
            if lines.isEmpty {
                Text("Weights stay the same next time. Hit the top of each rep range to move up.")
                    .font(.body).foregroundStyle(Theme.ink2)
            } else {
                VStack(alignment: .leading, spacing: Space.s2) {
                    ForEach(lines, id: \.self) { line in
                        Label(line, systemImage: "arrow.up.circle.fill").font(.body).foregroundStyle(Theme.ink)
                            .symbolRenderingMode(.hierarchical)
                    }
                }
            }
            Spacer()
            Button("Done", action: done).buttonStyle(.filled(large: true))
        }
        .padding(Space.s4)
    }
}
