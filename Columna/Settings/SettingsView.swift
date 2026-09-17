//
//  SettingsView.swift
//  Columna
//

import SwiftData
import SwiftUI

enum AppearancePreference {
    static let darkModeKey = "isDarkMode"
}

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var preferences: [ReaderPreferences]
    @AppStorage(AppearancePreference.darkModeKey) private var isDarkMode = false
    @AppStorage(JourneyProgress.onboardingKey) private var hasSeenOnboarding = true
    @AppStorage(ReadingStreak.completionDaysKey) private var completionDaysRaw = ""
    @AppStorage(ReadingStreak.gracePromptDayKey) private var gracePromptDay = ""
    @AppStorage(JourneyProgress.completedDayKey) private var completedCurriculumDay = 0
    @AppStorage(DailyReadingNotification.minutesKey) private var reminderMinutes =
        ReadingMoment.morning.defaultReminderMinutes

    private var reminderDate: Binding<Date> {
        Binding(
            get: { DailyReadingNotification.date(from: reminderMinutes) },
            set: { newDate in
                reminderMinutes = DailyReadingNotification.minutes(from: newDate)
                Task {
                    await DailyReadingNotification.requestAndSchedule(minutes: reminderMinutes)
                }
            }
        )
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("Dark Mode", isOn: $isDarkMode)
                        .tint(ColumnaPalette.column)
                } footer: {
                    Text("Applies a dim parchment look across the whole app.")
                }

                Section {
                    DatePicker(
                        "Daily reminder",
                        selection: reminderDate,
                        displayedComponents: .hourAndMinute
                    )
                } header: {
                    Text("Reminder")
                } footer: {
                    Text("One notification each day, at this time.")
                }

                Section {
                    ReadingSizeControl(zoom: ReaderPreferencesStore.sizeBinding(in: modelContext, preferences: preferences))
                } header: {
                    Text("Reading size")
                } footer: {
                    Text("How large the Holy See's Catechism pages appear in the app.")
                }

                Section {
                    Button("Replay introduction") {
                        hasSeenOnboarding = false
                    }
                    Button("Restart journey", role: .destructive) {
                        JourneyProgress.resetStartDate()
                        ReadingStreak.reset()
                        completionDaysRaw = ""
                        gracePromptDay = ""
                        completedCurriculumDay = 0
                    }
                }

                Section("Catechism") {
                    Link("Official Holy See text", destination: CatechismSource.defaultPage)
                }
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .scrollContentBackground(.hidden)
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear {
                _ = ReaderPreferencesStore.current(in: modelContext)
            }
        }
        .tint(ColumnaPalette.bronze)
    }
}

#Preview {
    SettingsView()
        .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
