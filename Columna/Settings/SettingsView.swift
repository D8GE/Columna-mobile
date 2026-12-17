import SwiftData
import SwiftUI

enum AppearancePreference {
    static let darkModeKey = "isDarkMode"
}

struct SettingsView: View {
    var onSwitchToBible: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppearancePreference.darkModeKey) private var isDarkMode = false
    @AppStorage(JourneyPartOrder.prayerFirstKey) private var startsWithChristianPrayer = false
    @AppStorage(ReadingStreak.completionDaysKey) private var completionDaysRaw = ""
    @AppStorage(ReadingStreak.gracePromptDayKey) private var gracePromptDay = ""
    @AppStorage(ReadingStreak.welcomeBackPromptDayKey) private var welcomeBackPromptDay = ""
    @AppStorage(ReadingXP.totalKey) private var totalXP = 0
    @AppStorage(JourneyProgress.completedDayKey) private var catechismCompletedDay = 0
    @AppStorage(BibleCourse.completedDayKey) private var bibleCompletedDay = 0
    @AppStorage(BibleChaptersPerDay.storageKey) private var chaptersPerDay = BibleChaptersPerDay.defaultValue
    @AppStorage(DailyReadingNotification.minutesKey) private var reminderMinutes =
        ReadingMoment.morning.defaultReminderMinutes
    @AppStorage(JourneyProgress.onboardingKey) private var hasSeenOnboarding = false
    @State private var showingWhatsNew = false
    @State private var shouldDismissAfterWhatsNew = false
    @State private var showingRestartConfirmation = false
    @State private var restartConfirmationText = ""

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
                    Button("What’s New") {
                        showingWhatsNew = true
                    }
                }

                Section {
                    NavigationLink("Appearance") {
                        AppearanceSettingsView(
                            chaptersPerDay: chaptersPerDayBinding,
                            isDarkMode: $isDarkMode
                        )
                    }
                }

                Section {
                    Toggle("Start with Christian Prayer", isOn: $startsWithChristianPrayer)
                        .tint(ColumnaPalette.column)
                        .onChange(of: startsWithChristianPrayer) {
                            JourneyProgress.syncCompletedDayWithCurrentOrder()
                            Task { await DailyReadingNotification.schedule() }
                        }
                } header: {
                    Text("Path")
                } footer: {
                    Text("After the Prologue, begin with Part Four — usually the gentlest place to start. Turn this off to follow the Catechism’s printed order.")
                }

                Section {
                    DatePicker(
                        "Daily reminder",
                        selection: reminderDate,
                        displayedComponents: .hourAndMinute
                    )
                } header: {
                    Text("Reminder")
                }

                Section {
                    Button("Show onboarding") {
                        hasSeenOnboarding = false
                    }
                } header: {
                    Text("Developer")
                } footer: {
                    Text("Reopens the first-run flow without clearing journey progress.")
                }

                Section {
                    Link("Read the Catechism on vatican.va", destination: CatechismSource.defaultPage)
                } header: {
                    Text("Source")
                } footer: {
                    Text("Columna reads the official Holy See text, unaltered.")
                }

                Section {
                    Link("Support", destination: AppVersion.support)
                    Link(AppVersion.supportEmailAddress, destination: AppVersion.supportEmail)
                } header: {
                    Text("Support")
                } footer: {
                    Text("Questions and bug reports go to \(AppVersion.supportEmailAddress).")
                }

                Section {
                    Button("Restart journey", role: .destructive) {
                        restartConfirmationText = ""
                        showingRestartConfirmation = true
                    }
                } footer: {
                    Text("Clears your streak, XP, and every finished sitting. This cannot be undone.")
                }

                Section {
                    SettingsFooter()
                        .listRowInsets(EdgeInsets(top: 12, leading: 0, bottom: 12, trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
            }
            .softTopScrollEdge()
            .scrollContentBackground(.hidden)
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                SheetDismissToolbarItem { dismiss() }
            }
            .onAppear {
                _ = ReaderPreferencesStore.current(in: modelContext)
            }
            .sheet(isPresented: $showingWhatsNew, onDismiss: {
                if shouldDismissAfterWhatsNew {
                    shouldDismissAfterWhatsNew = false
                    onSwitchToBible?()
                    dismiss()
                }
            }) {
                WhatsNewSheet {
                    shouldDismissAfterWhatsNew = true
                }
            }
            .sheet(isPresented: $showingRestartConfirmation, onDismiss: {
                restartConfirmationText = ""
            }) {
                RestartJourneyConfirmationSheet(
                    confirmationText: $restartConfirmationText,
                    onConfirm: {
                        restartJourney()
                        showingRestartConfirmation = false
                    }
                )
            }
        }
        .tint(ColumnaPalette.bronze)
        .appearancePreference(isDarkMode: isDarkMode)
        .presentationBackground(ColumnaPalette.parchment)
    }

    private var chaptersPerDayBinding: Binding<Int> {
        Binding(
            get: { BibleChaptersPerDay.clamp(chaptersPerDay) },
            set: { newValue in
                BibleCourse.setChaptersPerDay(newValue)
                chaptersPerDay = BibleChaptersPerDay.clamp(newValue)
                bibleCompletedDay = BibleCourse.completedDay()
                Task { await DailyReadingNotification.schedule() }
            }
        )
    }

    private func restartJourney() {
        JourneyProgress.resetStartDate()
        BibleCourse.reset()
        ReadingStreak.reset()
        ReadingXP.reset()
        ReadingPace.reset()
        completionDaysRaw = ""
        gracePromptDay = ""
        welcomeBackPromptDay = ""
        catechismCompletedDay = 0
        bibleCompletedDay = 0
        totalXP = 0
    }
}

private struct AppearanceSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var preferences: [ReaderPreferences]
    @Binding var chaptersPerDay: Int
    @Binding var isDarkMode: Bool

    var body: some View {
        List {
            Section {
                ReadingSizeControl(
                    zoom: ReaderPreferencesStore.sizeBinding(in: modelContext, preferences: preferences)
                )
            } header: {
                Text("Catechism")
            }

            Section {
                Picker("Chapters per day", selection: $chaptersPerDay) {
                    ForEach(BibleChaptersPerDay.range, id: \.self) { count in
                        Text("\(count)").tag(count)
                    }
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
                .accessibilityLabel("Chapters per day")
                .accessibilityValue("\(chaptersPerDay)")
            } header: {
                Text("Bible")
            } footer: {
                Text("How many Bible chapters each day’s sitting includes. Your place in the text is kept.")
            }

            Section {
                Toggle("Dark Mode", isOn: $isDarkMode)
                    .tint(ColumnaPalette.column)
            }
        }
        .softTopScrollEdge()
        .scrollContentBackground(.hidden)
        .background(ColumnaPalette.parchment.ignoresSafeArea())
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            _ = ReaderPreferencesStore.current(in: modelContext)
        }
    }
}

private struct RestartJourneyConfirmationSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var confirmationText: String
    let onConfirm: () -> Void

    @FocusState private var isFieldFocused: Bool

    private static let requiredPhrase = "RESTART"

    private var canConfirm: Bool {
        confirmationText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .caseInsensitiveCompare(Self.requiredPhrase) == .orderedSame
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                Text("Type \(Self.requiredPhrase) to erase your streak, XP, and finished sittings. Reflections you have written are kept.")
                    .font(.body)
                    .foregroundStyle(ColumnaPalette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)

                TextField(Self.requiredPhrase, text: $confirmationText)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.ink)
                    .textFieldStyle(.plain)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($isFieldFocused)
                    .onSubmit(confirmIfReady)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(ColumnaPalette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(ColumnaPalette.stone, lineWidth: 1)
                    )
                    .accessibilityLabel("Type \(Self.requiredPhrase) to confirm")

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 12) {
                    Button("Restart journey", role: .destructive, action: confirmIfReady)
                        .buttonStyle(ColumnaDestructiveButtonStyle())
                        .disabled(!canConfirm)
                        .accessibilityHint("Erases streak, XP, and finished sittings.")

                    Button("Keep my progress") {
                        dismiss()
                    }
                    .buttonStyle(ColumnaSecondaryButtonStyle())
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
                .padding(.top, 8)
                .background(ColumnaPalette.parchment.ignoresSafeArea())
            }
            .navigationTitle("Restart your journey?")
            .navigationBarTitleDisplayMode(.inline)
        }
        .tint(ColumnaPalette.bronze)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(ColumnaPalette.parchment)
        .task {
            try? await Task.sleep(for: .milliseconds(350))
            isFieldFocused = true
        }
    }

    private func confirmIfReady() {
        guard canConfirm else { return }
        onConfirm()
    }
}

private struct SettingsFooter: View {
    var body: some View {
        VStack(spacing: 10) {
            VStack(spacing: 10) {
                ColumnaLogoGlyph(size: 44, tint: ColumnaPalette.stone)

                Text("Columna")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .tracking(1.6)
                    .foregroundStyle(ColumnaPalette.inkMuted)

                Text(AppVersion.display)
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(ColumnaPalette.inkMuted.opacity(0.8))
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Columna, \(AppVersion.display)")

            HStack(spacing: 16) {
                Link("Support", destination: AppVersion.support)
                Link("Privacy Policy", destination: AppVersion.privacyPolicy)
            }
            .font(.caption)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct ColumnaLogoGlyph: View {
    let size: CGFloat
    let tint: Color

    var body: some View {
        tint
            .frame(width: size, height: size)
            .mask(
                Image("columna-logo-dark")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .luminanceToAlpha()
            )
            .accessibilityHidden(true)
    }
}

private enum AppVersion {
    static let support = URL(string: "https://www.readcolumna.com/support")!
    static let supportEmailAddress = "readcolumna@gmail.com"
    static let supportEmail = URL(string: "mailto:readcolumna@gmail.com")!
    static let privacyPolicy = URL(string: "https://www.readcolumna.com/privacy")!

    static var display: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "5"
        return "Version \(short) (\(build))"
    }
}

#Preview {
    SettingsView()
        .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
