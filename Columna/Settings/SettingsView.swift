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
    @AppStorage(JourneyPartOrder.prayerFirstKey) private var startsWithChristianPrayer = true
    @AppStorage(JourneyProgress.onboardingKey) private var hasSeenOnboarding = true
    @AppStorage(ReadingStreak.completionDaysKey) private var completionDaysRaw = ""
    @AppStorage(ReadingStreak.gracePromptDayKey) private var gracePromptDay = ""
    @AppStorage(ReadingXP.totalKey) private var totalXP = 0
    @AppStorage(JourneyProgress.completedDayKey) private var completedCurriculumDay = 0
    @AppStorage(DailyReadingNotification.minutesKey) private var reminderMinutes =
        ReadingMoment.morning.defaultReminderMinutes
    @State private var showingSectionCompletePreview = false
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

    private var totalSittings: Int { max(CatechismCatalog.days.count, 1) }
    private var completedSittings: Int { min(max(completedCurriculumDay, 0), totalSittings) }
    private var streak: Int { ReadingStreak.currentCount(stored: completionDaysRaw) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    SettingsHero(
                        completedSittings: completedSittings,
                        totalSittings: totalSittings,
                        streak: streak,
                        totalXP: totalXP
                    )
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }

                Section {
                    ReadingSizeControl(zoom: ReaderPreferencesStore.sizeBinding(in: modelContext, preferences: preferences))
                    Toggle("Dark Mode", isOn: $isDarkMode)
                        .tint(ColumnaPalette.column)
                } header: {
                    Text("Reading")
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
                    DatePicker(
                        "Daily reminder",
                        selection: reminderDate,
                        displayedComponents: .hourAndMinute
                    )
                } header: {
                    Text("Reminder")
                }

                Section {
                    Button("Replay introduction") {
                        hasSeenOnboarding = false
                    }
                    Button("Preview part celebration") {
                        showingSectionCompletePreview = true
                    }
                } header: {
                    Text("Revisit")
                }

                Section {
                    Link("Read the Catechism on vatican.va", destination: CatechismSource.defaultPage)
                } header: {
                    Text("Source")
                } footer: {
                    Text("Columna reads the official Holy See text, unaltered.")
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
            .scrollEdgeEffectStyle(.soft, for: .top)
            .scrollContentBackground(.hidden)
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                }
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
            .fullScreenCover(isPresented: $showingSectionCompletePreview) {
                SectionCompleteView(
                    completion: previewSectionCompletion,
                    earnedXP: ReadingXP.sectionBonus,
                    onContinue: { showingSectionCompletePreview = false }
                )
                .presentationBackground(ColumnaPalette.parchment)
                .interactiveDismissDisabled()
            }
        }
        .tint(ColumnaPalette.bronze)
        .appearancePreference(isDarkMode: isDarkMode)
        .presentationBackground(ColumnaPalette.parchment)
    }

    private func restartJourney() {
        JourneyProgress.resetStartDate()
        ReadingStreak.reset()
        ReadingXP.reset()
        completionDaysRaw = ""
        gracePromptDay = ""
        completedCurriculumDay = 0
        totalXP = 0
    }

    private var previewSectionCompletion: JourneySectionCompletion {
        let parts = CatechismCatalog.partsOutline
        let next = parts.dropFirst().first
        return JourneySectionCompletion(
            finishedPartName: parts.first?.name ?? CatechismCatalog.prologuePartName,
            nextPartName: next?.name,
            nextSectionTitle: next?.sections.first?.title
        )
    }
}

/// Requires typing RESTART so a destructive reset is not a single tap.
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

/// Bronze card at the top of Settings: where the reader stands on the path,
/// with the streak and XP they have earned getting there.
private struct SettingsHero: View {
    let completedSittings: Int
    let totalSittings: Int
    let streak: Int
    let totalXP: Int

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
                    Text("YOUR JOURNEY")
                        .font(.caption2.weight(.bold))
                        .tracking(1.4)
                        .foregroundStyle(ColumnaPalette.onBronze.opacity(0.78))
                    Text("\(completedSittings) of \(totalSittings) sittings")
                        .font(.system(.title3, design: .rounded).weight(.heavy))
                        .foregroundStyle(ColumnaPalette.onBronze)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(completedSittings)))
                        .animation(.snappy(duration: 0.22), value: completedSittings)
                }

                Spacer(minLength: 0)
            }

            progressTrack

            HStack(spacing: 0) {
                stat(symbol: "flame.fill", value: "\(streak)", label: "Day streak")
                rule
                stat(symbol: "star.fill", value: "\(totalXP)", label: "Total XP")
                rule
                stat(symbol: "book.closed.fill", value: "\(Int((fraction * 100).rounded()))%", label: "Complete")
            }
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
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(completedSittings) of \(totalSittings) sittings finished. \(streak) day streak. \(totalXP) total XP."
        )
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
            .accessibilityHidden(true)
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

/// Closing mark of the sheet: the Columna column, the name, and the build.
private struct SettingsFooter: View {
    var body: some View {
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
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Columna, \(AppVersion.display)")
    }
}

/// The app mark drawn from `columna-logo-dark`, whose white column on black is
/// used as a luminance mask so the glyph can take a parchment-friendly tint.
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
