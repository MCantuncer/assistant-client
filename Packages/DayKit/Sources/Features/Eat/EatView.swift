import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

struct EatView: View {
    @Environment(\.modelContext) private var context
    @Query private var profiles: [Profile]
    @Query(sort: \PlannedMeal.time) private var meals: [PlannedMeal]
    @Query private var mealLogs: [MealLog]
    @Query private var waterLogs: [WaterLog]
    @State private var editing: PlannedMeal?

    var body: some View {
        let logsToday = mealLogs.filter { Clock.isSameDay($0.day, .now) }
        let protein = logsToday.reduce(0) { $0 + $1.proteinG }
        let kcal = logsToday.reduce(0) { $0 + $1.kcal }
        let water = waterLogs.filter { Clock.isSameDay($0.day, .now) }.reduce(0) { $0 + $1.ml }
        let profile = profiles.first

        Screen(title: "Eat") {
            HStack(spacing: Space.s3) {
                if profile?.tracksProtein ?? true {
                    Card { Meter(title: "Protein", value: protein, goal: profile?.proteinTargetG ?? 0, unit: "g", color: Theme.eat) }
                }
                Card {
                    Meter(title: "Water", value: water / 1000, goal: (profile?.waterTargetMl ?? 0) / 1000, unit: "L", color: Theme.water, decimals: 1)
                }
            }
            .padding(.top, Space.s2)

            if let profile, profile.tracksCalories, profile.calorieTarget > 0 {
                Card { Meter(title: "Calories", value: kcal, goal: profile.calorieTarget, unit: "kcal", color: Theme.accent) }
                    .padding(.top, Space.s3)
            }

            HStack(spacing: Space.s2) {
                ForEach([250, 500], id: \.self) { ml in
                    Button {
                        context.insert(WaterLog(day: .now, ml: Double(ml)))
                    } label: {
                        Label("\(ml) ml", systemImage: "drop.fill")
                    }
                    .buttonStyle(.gray)
                }
            }
            .padding(.top, Space.s3)
            .sensoryFeedback(.impact(weight: .light), trigger: water)

            SectionHeader("Meals", trailing: "\(Set(logsToday.map(\.mealName)).count) of \(meals.count)")
            InsetGroup {
                ForEach(meals) { meal in
                    let log = logsToday.first { $0.mealName == meal.name }
                    MealRow(meal: meal, log: log,
                            ate: { context.insert(MealLog(day: .now, mealName: meal.name, proteinG: meal.proteinG, kcal: meal.kcal, asPlanned: true)) },
                            edit: { editing = meal },
                            undo: { if let log { context.delete(log) } })
                    if meal.id != meals.last?.id { RowDivider(inset: 58) }
                }
            }
        }
        .sheet(item: $editing) { meal in
            QuickEditMealSheet(meal: meal).presentationDetents([.medium])
        }
    }
}

struct MealRow: View {
    let meal: PlannedMeal
    let log: MealLog?
    let ate: () -> Void
    let edit: () -> Void
    let undo: () -> Void

    var body: some View {
        HStack(spacing: Space.s3) {
            IconTile(symbol: log == nil ? "fork.knife" : "checkmark", color: Theme.eat)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(meal.name).font(.body).foregroundStyle(Theme.ink)
                    Text(Clock.timeText(meal.time)).font(.subheadline.monospacedDigit()).foregroundStyle(Theme.ink3)
                }
                Text(log.map { $0.asPlanned ? "\(meal.detail) · \(Int($0.proteinG)) g" : "Edited · \(Int($0.proteinG)) g" } ?? "\(meal.detail) · \(Int(meal.proteinG)) g")
                    .font(.subheadline).foregroundStyle(Theme.ink2).lineLimit(1)
            }
            Spacer()
            if log == nil {
                Button("Ate", action: ate)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.onTint)
                    .padding(.horizontal, Space.s4)
                    .frame(minHeight: 32)
                    .background(Theme.eat, in: Capsule())
                    .buttonStyle(.plain)
                    .accessibilityLabel("Ate \(meal.name) as planned")
            }
        }
        .padding(.horizontal, Space.s4)
        .frame(minHeight: Space.row2)
        .contentShape(Rectangle())
        .contextMenu {
            if log == nil {
                Button("Ate as Planned", systemImage: "checkmark", action: ate)
                Button("Something Else", systemImage: "pencil", action: edit)
            } else {
                Button("Undo", systemImage: "arrow.uturn.backward", action: undo)
            }
        }
        .onTapGesture { if log == nil { edit() } }
        .sensoryFeedback(.success, trigger: log != nil)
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
