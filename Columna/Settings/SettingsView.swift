import SwiftData
import SwiftUI

enum AppearancePreference {
    static let darkModeKey = "isDarkMode"
}

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppearancePreference.darkModeKey) private var isDarkMode = false
    @AppStorage(JourneyPartOrder.prayerFirstKey) private var startsWithChristianPrayer = false
    @AppStorage(ReadingStreak.completionDaysKey) private var completionDaysRaw = ""
    @AppStorage(ReadingStreak.gracePromptDayKey) private var gracePromptDay = ""
    @AppStorage(ReadingXP.totalKey) private var totalXP = 0
    @AppStorage(JourneyProgress.completedDayKey) private var catechismCompletedDay = 0
    @AppStorage(BibleCourse.completedDayKey) private var bibleCompletedDay = 0
    @AppStorage(BibleChaptersPerDay.storageKey) private var chaptersPerDay = BibleChaptersPerDay.defaultValue
    @AppStorage(DailyReadingNotification.minutesKey) private var reminderMinutes =
        ReadingMoment.morning.defaultReminderMinutes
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

    private var streak: Int { ReadingStreak.currentCount(stored: completionDaysRaw) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    SettingsHero(
                        catechismCompletedDay: catechismCompletedDay,
                        bibleCompletedDay: bibleCompletedDay,
                        streak: streak,
                        totalXP: totalXP
                    )
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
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
                        }
                } header: {
                    Text("Path")
                } footer: {
                    Text("After the Prologue, begin with Part Four — usually the gentlest place to start. Turn this off to follow the Catechism’s printed order.")
                }

                Section {
                    NavigationLink("Preview illustrations") {
                        JourneyIllustrationPreview()
                    }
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
            }
        )
    }

    private func restartJourney() {
        JourneyProgress.resetStartDate()
        ReadingStreak.reset()
        ReadingXP.reset()
        ReadingPace.reset()
        BibleCourse.reset()
        completionDaysRaw = ""
        gracePromptDay = ""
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

private struct JourneyIllustrationPreview: View {
    private struct Item: Identifiable {
        let title: String
        let scene: JourneyPixelScene
        var id: String { title }
    }

    private let items = [
        Item(title: CatechismPart.professionOfFaith.title, scene: .nativity),
        Item(title: CatechismPart.celebrationOfMystery.title, scene: .altar),
        Item(title: CatechismPart.lifeInChrist.title, scene: .way),
        Item(title: CatechismPart.christianPrayer.title, scene: .oratory),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 36) {
                ForEach(items) { item in
                    VStack(alignment: .leading, spacing: 12) {
                        Text(item.title)
                            .font(.headline)
                            .foregroundStyle(ColumnaPalette.ink)
                            .padding(.horizontal, 20)
                        JourneySceneFooter(scene: item.scene)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.top, 20)
            .padding(.bottom, 32)
        }
        .softTopScrollEdge()
        .background(ColumnaPalette.parchment.ignoresSafeArea())
        .navigationTitle("Illustrations")
        .navigationBarTitleDisplayMode(.inline)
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

private struct SettingsHero: View {
    let catechismCompletedDay: Int
    let bibleCompletedDay: Int
    let streak: Int
    let totalXP: Int

    @State private var focusedText: ReadingText

    init(
        catechismCompletedDay: Int,
        bibleCompletedDay: Int,
        streak: Int,
        totalXP: Int
    ) {
        self.catechismCompletedDay = catechismCompletedDay
        self.bibleCompletedDay = bibleCompletedDay
        self.streak = streak
        self.totalXP = totalXP
        _focusedText = State(initialValue: ReadingCourse.storedText())
    }

    private var totalSittings: Int {
        max(ReadingCourse.days(for: focusedText).count, 1)
    }

    private var completedSittings: Int {
        let completed = focusedText == .bible ? bibleCompletedDay : catechismCompletedDay
        return min(max(completed, 0), totalSittings)
    }

    private var fraction: Double {
        guard totalSittings > 0 else { return 0 }
        return Double(completedSittings) / Double(totalSittings)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(ColumnaPalette.onBronze.opacity(0.18))
                        .frame(width: 56, height: 56)
                    ColumnaLogoGlyph(size: 34, tint: ColumnaPalette.onBronze)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(focusedText.title.uppercased())
                        .font(.caption2.weight(.bold))
                        .tracking(1.4)
                        .foregroundStyle(ColumnaPalette.onBronze.opacity(0.78))
                        .contentTransition(.opacity)
                        .animation(.snappy(duration: 0.22), value: focusedText)

                    Text("\(completedSittings) of \(totalSittings) sittings")
                        .font(.system(.title3, design: .rounded).weight(.heavy))
                        .foregroundStyle(ColumnaPalette.onBronze)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(completedSittings)))
                        .animation(.snappy(duration: 0.22), value: completedSittings)
                        .accessibilityLabel(
                            "\(focusedText.title): \(completedSittings) of \(totalSittings) sittings finished. \(streak) day streak. \(totalXP) total XP."
                        )
                }

                Spacer(minLength: 0)
            }

            progressTrack
                .accessibilityHidden(true)

            HStack(spacing: 0) {
                stat(symbol: "flame.fill", value: "\(streak)", label: "Day streak")
                rule
                stat(symbol: "star.fill", value: "\(totalXP)", label: "Total XP")
                rule
                stat(symbol: "book.closed.fill", value: "\(Int((fraction * 100).rounded()))%", label: "Complete")
            }
            .accessibilityHidden(true)

            SettingsJourneyPicker(selection: $focusedText)
        }
        .padding(20)
        .background(
            LinearGradient(
                colors: [ColumnaPalette.bronze, ColumnaPalette.bronzeDeep],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(ColumnaPalette.onBronze.opacity(0.18), lineWidth: 1)
        )
        .shadow(color: ColumnaPalette.bronzeEdge.opacity(0.28), radius: 12, y: 6)
    }

    private var progressTrack: some View {
        Capsule()
            .fill(ColumnaPalette.onBronze.opacity(0.24))
            .frame(height: 10)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(ColumnaPalette.onBronze)
                        .frame(width: max(proxy.size.width * fraction, fraction > 0 ? 10 : 0))
                        .animation(.snappy(duration: 0.3), value: fraction)
                }
            }
    }

    private var rule: some View {
        Rectangle()
            .fill(ColumnaPalette.onBronze.opacity(0.22))
            .frame(width: 1, height: 34)
    }

    private func stat(symbol: String, value: String, label: String) -> some View {
        VStack(spacing: 5) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.caption.weight(.semibold))
                Text(value)
                    .font(.system(.headline, design: .rounded).weight(.heavy))
                    .monospacedDigit()
            }
            .foregroundStyle(ColumnaPalette.onBronze)

            Text(label.uppercased())
                .font(.caption2.weight(.bold))
                .tracking(0.6)
                .foregroundStyle(ColumnaPalette.onBronze.opacity(0.74))
        }
        .frame(maxWidth: .infinity)
    }
}

private struct SettingsJourneyPicker: View {
    @Binding var selection: ReadingText

    var body: some View {
        HStack(spacing: 0) {
            ForEach(ReadingText.allCases) { text in
                Button {
                    guard selection != text else { return }
                    ColumnaSound.tap.play()
                    withAnimation(.snappy(duration: 0.22)) {
                        selection = text
                    }
                } label: {
                    Text(text.title)
                        .font(.caption.weight(.bold))
                        .tracking(1.1)
                        .textCase(.uppercase)
                        .foregroundStyle(
                            selection == text
                                ? ColumnaPalette.bronzeDeep
                                : ColumnaPalette.onBronze.opacity(0.72)
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background {
                            if selection == text {
                                Capsule(style: .continuous)
                                    .fill(ColumnaPalette.onBronze)
                                    .shadow(color: ColumnaPalette.bronzeEdge.opacity(0.2), radius: 2, y: 1)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(text.title)
                .accessibilityAddTraits(selection == text ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(4)
        .background(ColumnaPalette.onBronze.opacity(0.18), in: Capsule(style: .continuous))
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.selection, trigger: selection)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Journey progress")
        .accessibilityHint("Shows Catechism or Bible progress without changing your reading path.")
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
