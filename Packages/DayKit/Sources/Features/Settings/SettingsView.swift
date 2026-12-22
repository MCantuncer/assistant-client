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
    @State private var confirmRedo = false

    var body: some View {
        Form {
            if let profile = profiles.first {
                Section("Targets") {
                    Stepper("Protein \(Int(profile.proteinTargetG)) g", value: Bindable(profile).proteinTargetG, in: 40...300, step: 5)
                    Stepper("Water \(String(format: "%.1f", profile.waterTargetMl / 1000)) L", value: Bindable(profile).waterTargetMl, in: 1000...6000, step: 100)
                    Toggle("Track Protein", isOn: Bindable(profile).tracksProtein)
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
                Button("Redo the Interview") { confirmRedo = true }
            } footer: {
                Text("Writes a new plan. Your history and working weights are kept.")
            }
        }
        .tint(Theme.accent)
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .navigationTitle("Settings")
        .confirmationDialog("Write a new plan?", isPresented: $confirmRedo, titleVisibility: .visible) {
            Button("Redo the Interview") { profiles.first?.onboardingDone = false }
        }
    }
}
