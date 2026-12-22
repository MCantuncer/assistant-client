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
    @State private var editing: PlannedMeal?
    @State private var postponing = false
    @State private var showSettings = false

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            content(now: timeline.date)
        }
        .sheet(item: $editing) { meal in
            QuickEditMealSheet(meal: meal).presentationDetents([.medium])
        }
        .navigationDestination(isPresented: $showSettings) { SettingsView() }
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

        return TabScreen(title: "Eat", overline: Clock.headerDate(now)) {
            Menu {
                Button("Settings", systemImage: "gearshape") { showSettings = true }
            } label: {
                HeaderButtonLabel()
            }
            .accessibilityLabel("More")
        } content: {
            MetersCard(
                protein: profile?.tracksProtein ?? true ? (protein, profile?.proteinTargetG ?? 0) : nil,
                water: (water, profile?.waterTargetMl ?? 0),
                addWater: { context.insert(WaterLog(day: .now, ml: Double($0))) }
            )
            .padding(.bottom, 10)

            if let next {
                let start = DayPlanner.at(next.time + (postponed ?? 0), on: now, calendar: .current)
                UpNextCard(
                    overline: "Up Next",
                    title: next.name,
                    subtitle: "\(Clock.time(start)) · \(next.detail) · \(Int(next.proteinG)) g",
                    primary: ("Log Meal", { log(next) }),
                    secondary: ("Something Else", { editing = next })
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
                        meal: meal, log: entry,
                        logAsPlanned: { log(meal) },
                        open: { editing = meal },
                        undo: { if let entry { context.delete(entry) } }
                    )
                    if meal.id != meals.last?.id { RowDivider(inset: 16 + 42 + 12) }
                }
            }
        }
    }

    private func log(_ meal: PlannedMeal) {
        context.insert(MealLog(day: .now, mealName: meal.name, proteinG: meal.proteinG, kcal: meal.kcal, asPlanned: true))
    }
}

/// Protein and water side by side, with quick water chips.
struct MetersCard: View {
    let protein: (value: Double, goal: Double)?
    let water: (value: Double, goal: Double)
    let addWater: (Int) -> Void

    var body: some View {
        Card {
            HStack(alignment: .top, spacing: 0) {
                if let protein {
                    meter("Protein", symbol: "bolt", value: "\(Int(protein.value))", goal: "/ \(Int(protein.goal)) g",
                          progress: protein.goal > 0 ? protein.value / protein.goal : 0)
                    Rectangle().fill(Theme.line).frame(width: 0.5).padding(.horizontal, Space.s4)
                }
                meter("Water", symbol: "drop", value: String(format: "%.1f", water.value / 1000), goal: String(format: "/ %.1f L", water.goal / 1000),
                      progress: water.goal > 0 ? water.value / water.goal : 0)
            }
            .fixedSize(horizontal: false, vertical: true)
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
    let log: MealLog?
    let logAsPlanned: () -> Void
    let open: () -> Void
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
                        Text(meal.name).font(.body).foregroundStyle(log == nil ? Theme.ink : Theme.ink2)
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
            .accessibilityLabel(log == nil ? "Log \(meal.name) as planned" : "\(meal.name) logged. Undo")
            .padding(.trailing, -6)
        }
        .padding(.horizontal, Space.s4)
        .frame(minHeight: Space.row2)
        .contextMenu {
            if log == nil {
                Button("Log as Planned", systemImage: "checkmark", action: logAsPlanned)
                Button("Something Else", systemImage: "pencil", action: open)
            } else {
                Button("Undo", systemImage: "arrow.uturn.backward", action: undo)
            }
        }
        .sensoryFeedback(.success, trigger: log != nil)
    }

    private var detail: String {
        guard let log else { return "\(meal.detail) · \(Int(meal.proteinG)) g" }
        return log.asPlanned ? "\(meal.detail) · \(Int(log.proteinG)) g" : "Something else · \(Int(log.proteinG)) g"
    }
}

/// "Something Else": log a different meal with a protein amount, no typing required.
struct QuickEditMealSheet: View {
    let meal: PlannedMeal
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
                    .onChange(of: portion) { _, p in protein = (meal.proteinG * p).rounded() }
                    Stepper("Protein \(Int(protein)) g", value: $protein, in: 0...200, step: 5)
                } footer: {
                    Text("Planned: \(meal.detail), \(Int(meal.proteinG)) g protein.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle(meal.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Log") {
                        context.insert(MealLog(day: .now, mealName: meal.name, proteinG: protein, kcal: meal.kcal * portion, asPlanned: false))
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear { protein = meal.proteinG }
        }
    }
}
