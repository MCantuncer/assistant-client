import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

/// Eat: protein and water, the next meal, and the day's meals with one-tap logging.
struct EatView: View {
    @Environment(\.modelContext) private var context
    @Query private var profiles: [Profile]
    @Query(sort: \PlannedMeal.time) private var meals: [PlannedMeal]
    @Query private var mealLogs: [MealLog]
    @Query private var waterLogs: [WaterLog]
    @Query private var postponements: [Postponement]
    @Query private var routines: [Routine]
    @State private var editing: PlannedMeal?
    @State private var opened: PlannedMeal?
    private var cooking = Cooking.shared
    @State private var postponing = false
    @State private var showSettings = false

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            content(now: timeline.date)
        }
        .sheet(item: $editing) { meal in
            QuickEditMealSheet(meal: meal, planned: planned(meal, on: .now))
                .presentationDetents([.medium, .large])
        }
        .sheet(item: $opened) { meal in
            recipe(for: meal)
        }
        .navigationDestination(isPresented: $showSettings) { SettingsView() }
        .onAppear {
            guard let demo = LaunchOptions.recipe, let meal = meals.first(where: { $0.name == demo.meal }) else { return }
            if demo.cooking, let idea = planned(meal, on: .now).idea {
                for index in idea.steps.indices.prefix(2) where !cooking.isDone(RecipeSheet.stepID(index, of: idea, meal: meal.name)) {
                    cooking.toggleDone(RecipeSheet.stepID(index, of: idea, meal: meal.name))
                }
            }
            opened = meal
        }
        .sheet(isPresented: $postponing) {
            PostponeSheet(area: .eat).presentationDetents([.height(360)])
        }
    }

    private func content(now: Date) -> some View {
        let logsToday = mealLogs.filter { Clock.isSameDay($0.day, now) }
        let logged = Set(logsToday.map(\.mealName))
        let protein = logsToday.reduce(0) { $0 + $1.proteinG }
        let water = waterLogs.filter { Clock.isSameDay($0.day, now) }.reduce(0) { $0 + $1.ml }
        let postponed = postponements.first { $0.area == .eat && Clock.isSameDay($0.day, now) }?.minutes
        let profile = profiles.first
        let next = meals.first { !logged.contains($0.name) }
        let ideas = meals.ideas(on: now, for: profile, swaps: cooking.swaps(on: now))
        let trainingDay = routines.contains { $0.weekdays.contains(Clock.weekday(now)) }

        return TabScreen(title: String(localized: "Eat"), overline: Clock.headerDate(now)) {
            Menu {
                Button("Settings", systemImage: "gearshape") { showSettings = true }
            } label: {
                HeaderButtonLabel()
            }
            .accessibilityLabel("More")
        } content: {
            MetersCard(
                protein: profile?.tracksProtein ?? true ? (protein, profile?.proteinTargetG ?? 0) : nil,
                water: (water, profile?.waterTarget(trainingDay: trainingDay) ?? 0),
                calories: profile?.tracksCalories == true ? (logsToday.reduce(0) { $0 + $1.kcal }, profile?.calorieTarget ?? 0) : nil,
                addWater: { context.insert(WaterLog(day: .now, ml: Double($0))) }
            )
            .padding(.bottom, 10)

            if let next {
                let start = DayPlanner.at(next.time + (postponed ?? 0), on: now, calendar: .current)
                let dish = ideas[next.name]?.shownTitle ?? Content.text(next.detail)
                UpNextCard(
                    overline: String(localized: "Up Next"),
                    title: Content.text(next.name),
                    subtitle: "\(Clock.time(start)) · \(dish) · \(Int(planned(next, on: now).proteinG)) g",
                    primary: (String(localized: "Log Meal"), { log(next) }),
                    secondary: (String(localized: "Something Else"), { editing = next })
                ) {
                    if let postponed {
                        Text("Postponed \(Clock.duration(postponed))").font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink2)
                    } else {
                        Button { postponing = true } label: {
                            Label("Postpone", systemImage: "clock").labelStyle(.titleAndIcon)
                        }
                        .buttonStyle(.smallChip)
                    }
                }
            }

            HStack(alignment: .firstTextBaseline) {
                Text("Meals").font(.title3.weight(.semibold)).foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(logged.count) of \(meals.count) logged").font(.subheadline).foregroundStyle(Theme.ink2)
            }
            .padding(.horizontal, 4)
            .padding(.top, 22)
            .padding(.bottom, 10)

            InsetGroup {
                ForEach(meals) { meal in
                    let entry = logsToday.first { $0.mealName == meal.name }
                    MealRow(
                        meal: meal, title: ideas[meal.name]?.shownTitle ?? Content.text(meal.detail), proteinG: planned(meal, on: now).proteinG,
                        log: entry,
                        logAsPlanned: { log(meal) },
                        open: { if ideas[meal.name] == nil { editing = meal } else { opened = meal } },
                        somethingElse: { editing = meal },
                        undo: { if let entry { context.delete(entry) } }
                    )
                    if meal.id != meals.last?.id { RowDivider(inset: 16 + 42 + 12) }
                }
            }

            if let profile, profile.hasBodyNumbers {
                Text(
                    "\(Int(profile.calorieTarget).formatted()) kcal a day, with \(Int(profile.carbsTargetG)) g carbohydrate and \(Int(profile.fatTargetG)) g fat. Tap a meal for its recipe."
                )
                .font(.footnote).foregroundStyle(Theme.ink2)
                .padding(.horizontal, 4)
                .padding(.top, Space.s3)
            }
        }
    }

    private func log(_ meal: PlannedMeal) {
        let planned = planned(meal, on: .now)
        context.insert(MealLog(day: .now, mealName: meal.name, proteinG: planned.proteinG, kcal: planned.kcal, asPlanned: true))
    }

    /// What the meal gives when eaten as planned: the day's recipe, or the plan's share without one.
    private func planned(_ meal: PlannedMeal, on date: Date) -> (proteinG: Double, kcal: Double, idea: MealIdea?) {
        guard let idea = meals.ideas(on: date, for: profiles.first, swaps: cooking.swaps(on: date))[meal.name] else {
            return (meal.proteinG, meal.kcal, nil)
        }
        return (idea.proteinG.rounded(), (idea.kcal / 10).rounded() * 10, idea)
    }

    @ViewBuilder
    private func recipe(for meal: PlannedMeal) -> some View {
        let logsToday = mealLogs.filter { Clock.isSameDay($0.day, .now) }
        let entry = logsToday.first { $0.mealName == meal.name }
        if let idea = planned(meal, on: .now).idea {
            RecipeSheet(
                meal: meal, idea: idea, isLogged: entry != nil,
                proteinBefore: logsToday.filter { $0.mealName != meal.name }.reduce(0) { $0 + $1.proteinG },
                proteinGoal: profiles.first?.proteinTargetG ?? 0,
                logMeal: { log(meal) }
            )
        }
    }
}

/// Protein and water side by side, with quick water chips.
struct MetersCard: View {
    let protein: (value: Double, goal: Double)?
    let water: (value: Double, goal: Double)
    /// Only when the user logs calories.
    var calories: (value: Double, goal: Double)?
    let addWater: (Int) -> Void

    var body: some View {
        Card {
            HStack(alignment: .top, spacing: 0) {
                if let protein {
                    meter(String(localized: "Protein"), symbol: "bolt", value: "\(Int(protein.value))", goal: "/ \(Int(protein.goal)) g",
                          progress: protein.goal > 0 ? protein.value / protein.goal : 0)
                    Rectangle().fill(Theme.line).frame(width: 0.5).padding(.horizontal, Space.s4)
                }
                meter(String(localized: "Water"), symbol: "drop", value: (water.value / 1000).formatted(.number.precision(.fractionLength(1))),
                      goal: "/ \((water.goal / 1000).formatted(.number.precision(.fractionLength(1)))) L",
                      progress: water.goal > 0 ? water.value / water.goal : 0)
            }
            .fixedSize(horizontal: false, vertical: true)
            if let calories {
                meter(String(localized: "Calories"), symbol: "flame", value: Int(calories.value).formatted(), goal: "/ \(Int(calories.goal).formatted()) kcal",
                      progress: calories.goal > 0 ? calories.value / calories.goal : 0)
            }
            HStack(spacing: Space.s2) {
                ForEach([250, 500], id: \.self) { ml in
                    Button("+ \(ml) ml") { addWater(ml) }
                        .buttonStyle(.chip)
                        .accessibilityLabel("Add \(ml) millilitres of water")
                }
                Spacer()
            }
            .padding(.top, 4)
            .sensoryFeedback(.impact(weight: .light), trigger: water.value)
        }
    }

    private func meter(_ title: String, symbol: String, value: String, goal: String, progress: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: symbol).font(.system(size: 11, weight: .semibold))
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.ink2)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.metric(28)).foregroundStyle(Theme.ink)
                Text(goal).font(.footnote).foregroundStyle(Theme.ink2)
            }
            ProgressBar(progress: progress)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Time, name and detail, and a circle that logs the meal as planned.
struct MealRow: View {
    let meal: PlannedMeal
    /// Today's idea for the meal.
    let title: String
    /// Protein when eaten as planned.
    let proteinG: Double
    let log: MealLog?
    let logAsPlanned: () -> Void
    let open: () -> Void
    let somethingElse: () -> Void
    let undo: () -> Void

    var body: some View {
        HStack(spacing: Space.s3) {
            Button {
                if log == nil { open() }
            } label: {
                HStack(spacing: Space.s3) {
                    Text(Clock.timeText(meal.time))
                        .font(.subheadline.monospacedDigit()).foregroundStyle(Theme.ink2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(width: 42, alignment: .leading)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Content.text(meal.name)).font(.body).foregroundStyle(log == nil ? Theme.ink : Theme.ink2)
                        Text(detail).font(.footnote).foregroundStyle(Theme.ink2).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                if log == nil { logAsPlanned() } else { undo() }
            } label: {
                CheckCircle(done: log != nil)
                    .frame(width: Space.tapMin, height: Space.tapMin)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(log == nil
                ? String(localized: "Log \(Content.text(meal.name)) as planned")
                : String(localized: "\(Content.text(meal.name)) logged. Undo"))
            .padding(.trailing, -6)
        }
        .padding(.horizontal, Space.s4)
        .frame(minHeight: Space.row2)
        .contextMenu {
            if log == nil {
                Button("Log as Planned", systemImage: "checkmark", action: logAsPlanned)
                Button("Something Else", systemImage: "pencil", action: somethingElse)
            } else {
                Button("Undo", systemImage: "arrow.uturn.backward", action: undo)
            }
        }
        .sensoryFeedback(.success, trigger: log != nil)
    }

    private var detail: String {
        guard let log else { return "\(title) · \(Int(proteinG)) g" }
        return log.asPlanned ? "\(title) · \(Int(log.proteinG)) g" : String(localized: "Something else · \(Int(log.proteinG)) g")
    }
}

/// "Something Else": log a different meal with a protein amount, no typing required.
struct QuickEditMealSheet: View {
    let meal: PlannedMeal
    /// The meal as planned today.
    let planned: (proteinG: Double, kcal: Double, idea: MealIdea?)
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var protein: Double = 0
    @State private var portion = 1.0

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Portion", selection: $portion) {
                        Text("Half").tag(0.5)
                        Text("As Planned").tag(1.0)
                        Text("Bigger").tag(1.5)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: portion) { _, p in protein = (planned.proteinG * p).rounded() }
                    Stepper("Protein \(Int(protein)) g", value: $protein, in: 0...200, step: 5)
                } footer: {
                    Text("Planned: \(Int(planned.proteinG)) g protein.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle(Content.text(meal.name))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Log") {
                        context.insert(MealLog(day: .now, mealName: meal.name, proteinG: protein, kcal: planned.kcal * portion, asPlanned: false))
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear { protein = planned.proteinG }
        }
    }
}

extension MealIdea {
    static var language: Language { AppLanguage.isTurkish ? .tr : .en }

    /// The dish name in the app's language.
    var shownTitle: String { titles(Self.language) }
}
