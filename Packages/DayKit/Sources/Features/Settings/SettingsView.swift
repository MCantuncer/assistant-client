import DesignSystem
import Domain
import EventKit
import Integrations
import Persistence
import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(HealthService.self) private var health
    @Environment(CalendarService.self) private var calendars
    @Query private var profiles: [Profile]
    @AppStorage("appearance") private var appearance = Appearance.dark

    var body: some View {
        Form {
            if let profile = profiles.first {
                Section("Targets") {
                    Stepper("Protein \(Int(profile.proteinTargetG)) g", value: Bindable(profile).proteinTargetG, in: 40...300, step: 5)
                    Stepper("Water \(Measure.liters(profile.waterTargetMl))", value: Bindable(profile).waterTargetMl, in: 1000...6000, step: 100)
                    if profile.waterTrainingDayMl > 0 {
                        Stepper(
                            "Training Days \(Measure.liters(profile.waterTrainingDayMl))",
                            value: Bindable(profile).waterTrainingDayMl, in: 1000...6500, step: 100
                        )
                    }
                    if profile.stepGoal > 0 {
                        Stepper("Steps \(profile.stepGoal.formatted())", value: Bindable(profile).stepGoal, in: 2000...20000, step: 500)
                    }
                    Toggle("Track Protein", isOn: Bindable(profile).tracksProtein)
                    if profile.calorieTarget > 0 {
                        LabeledContent("Calories", value: "\(Int(profile.calorieTarget).formatted()) kcal")
                        Toggle("Log Calories", isOn: Bindable(profile).tracksCalories)
                    }
                }
                Section("Schedule") {
                    TimeRow(title: "Training", minutes: Bindable(profile).trainingTime).padding(.horizontal, -Space.s4)
                    TimeRow(title: "Work Starts", minutes: Bindable(profile).workStart).padding(.horizontal, -Space.s4)
                    TimeRow(title: "Work Ends", minutes: Bindable(profile).workEnd).padding(.horizontal, -Space.s4)
                    TimeRow(title: "Wake Up", minutes: Bindable(profile).wakeTime).padding(.horizontal, -Space.s4)
                    TimeRow(title: "Sleep", minutes: Bindable(profile).sleepTime).padding(.horizontal, -Space.s4)
                }
            }

            Section {
                if health.requested {
                    LabeledContent("Apple Health", value: "Connected")
                } else {
                    Button("Connect Apple Health") { Task { await health.requestAccess() } }
                }
                if calendars.authorized {
                    ForEach(calendars.calendars, id: \.calendarIdentifier) { cal in
                        Toggle(isOn: Binding(get: { calendars.isOn(cal) }, set: { calendars.set(cal, on: $0) })) {
                            VStack(alignment: .leading) {
                                Text(cal.title)
                                Text(cal.source.title).font(.footnote).foregroundStyle(Theme.ink2)
                            }
                        }
                    }
                } else {
                    Button("Connect Calendars") { Task { await calendars.requestAccess() } }
                }
            } header: {
                Text("Connections")
            } footer: {
                Text("To see more Google accounts, add them in iOS Settings > Apps > Calendar > Calendar Accounts.")
            }

            Section("Appearance") {
                Picker("Theme", selection: $appearance) {
                    ForEach(Appearance.allCases) { Text($0.title).tag($0) }
                }
            }

            Section {
                Button("Change My Answers") { profiles.first?.onboardingDone = false }
            } footer: {
                Text("Your history and working weights are kept. Dayvam gives general guidance, not medical advice.")
            }
        }
        .tint(Theme.accent)
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .navigationTitle("Settings")
    }
}
