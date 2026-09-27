//
//  OnboardingView.swift
//  Columna
//
//  Five short steps behind one progress bar: what this is, when you'll read,
//  how large the Holy See's page should be, a live Day 1 sitting, then the
//  first flame. The reader meets the real text before being asked to commit.
//

import SwiftData
import SwiftUI

enum OnboardingStep: Int, CaseIterable {
    case welcome
    case moment
    case zoom
    case reading
    case streak

    var progress: Double {
        Double(rawValue + 1) / Double(OnboardingStep.allCases.count)
    }
}

enum ReadingOutcome {
    case completed
    case skipped
}

struct OnboardingView: View {
    @Binding var hasSeenOnboarding: Bool

    @AppStorage(JourneyProgress.readingMomentKey) private var readingMomentRaw = ""
    @State private var step: OnboardingStep = .welcome
    @State private var goingForward = true
    @State private var readingOutcome: ReadingOutcome = .skipped

    private var selectedMoment: ReadingMoment? {
        ReadingMoment(rawValue: readingMomentRaw)
    }

    var body: some View {
        ZStack {
            ColumnaPalette.parchment.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 12)

                Group {
                    switch step {
                    case .welcome:
                        OnboardingWelcomeStep { move(to: .moment) }
                    case .moment:
                        OnboardingMomentStep(selection: $readingMomentRaw) { move(to: .zoom) }
                    case .zoom:
                        OnboardingZoomStep { move(to: .reading) }
                    case .reading:
                        OnboardingReadingDemo { outcome in
                            readingOutcome = outcome
                            move(to: .streak)
                        }
                    case .streak:
                        StreakIgnitionView(
                            isLit: readingOutcome == .completed,
                            playsButtonHaptic: true
                        ) {
                            ColumnaSound.tap.play()
                            finish()
                        }
                    }
                }
                .id(step)
                .transition(.asymmetric(
                    insertion: .move(edge: goingForward ? .trailing : .leading).combined(with: .opacity),
                    removal: .opacity
                ))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 14) {
            Button {
                ColumnaSound.tap.play()
                goBack()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.bold))
                    .foregroundStyle(ColumnaPalette.inkMuted)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(ColumnaTapHapticStyle())
            .accessibilityLabel("Back")
            .opacity(canGoBack ? 1 : 0)
            .disabled(!canGoBack)

            OnboardingProgressBar(progress: step.progress)
                .frame(height: 12)
        }
    }

    private var canGoBack: Bool {
        step == .moment || step == .zoom || step == .reading
    }

    private func move(to next: OnboardingStep) {
        goingForward = next.rawValue > step.rawValue
        withAnimation(.snappy(duration: 0.38)) {
            step = next
        }
    }

    private func goBack() {
        guard let previous = OnboardingStep(rawValue: step.rawValue - 1) else { return }
        move(to: previous)
    }

    private func finish() {
        JourneyProgress.markJourneyStartedIfNeeded()
        hasSeenOnboarding = true
    }
}

/// Filled track that springs forward on each step. Goal-gradient: the closer
/// the end looks, the more likely people push through.
struct OnboardingProgressBar: View {
    let progress: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(ColumnaPalette.stone.opacity(0.35))
                Capsule()
                    .fill(ColumnaPalette.bronze)
                    .frame(width: max(12, geo.size.width * progress))
                    .overlay(alignment: .top) {
                        Capsule()
                            .fill(ColumnaPalette.onBronze.opacity(0.35))
                            .frame(height: 3)
                            .padding(.horizontal, 5)
                            .padding(.top, 2.5)
                    }
            }
        }
        .animation(.spring(response: 0.55, dampingFraction: 0.75), value: progress)
        .accessibilityElement()
        .accessibilityLabel("Setup progress")
        .accessibilityValue("\(Int(progress * 100)) percent")
    }
}

// MARK: - Step 1: Welcome

private struct OnboardingWelcomeStep: View {
    let onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = false

    private let facts: [(symbol: String, title: String, detail: String)] = [
        ("hourglass", "About five minutes", "That's one sitting. Then you're done for the day."),
        ("point.bottomleft.forward.to.point.topright.scurvepath.fill", "One path, in order", "From the Prologue forward. Finish a sitting and the next one unlocks."),
        ("building.columns.fill", "The official text", "We open the Holy See's own pages and never keep a copy.")
    ]

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 12)

            emblem
                .padding(.bottom, 26)

            Text("COLUMNA")
                .font(.caption.weight(.semibold))
                .tracking(3)
                .foregroundStyle(ColumnaPalette.bronze)
                .padding(.bottom, 10)

            Text("The whole Catechism,\na few minutes a day.")
                .font(.largeTitle.weight(.semibold))
                .foregroundStyle(ColumnaPalette.ink)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            Color.clear
                .frame(height: 22)
                .padding(.top, 10)

            VStack(spacing: 14) {
                ForEach(facts.indices, id: \.self) { index in
                    factRow(facts[index])
                        .opacity(revealed ? 1 : 0)
                        .offset(y: revealed ? 0 : 14)
                        .animation(
                            reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.8).delay(0.25 + Double(index) * 0.1),
                            value: revealed
                        )
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 30)

            Spacer(minLength: 16)

            Button("Get started") {
                ColumnaSound.tap.play()
                onContinue()
            }
                .buttonStyle(ColumnaPrimaryButtonStyle.onboarding)
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
        }
        .onAppear { revealed = true }
    }

    private var emblem: some View {
        ZStack {
            Circle()
                .fill(ColumnaPalette.bronze.opacity(0.18))
                .frame(width: 148, height: 148)
                .modifier(BreathingModifier(enabled: !reduceMotion))

            Circle()
                .fill(
                    LinearGradient(
                        colors: [ColumnaPalette.bronze, ColumnaPalette.bronzeDeep],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 110, height: 110)
                .shadow(color: ColumnaPalette.bronze.opacity(0.45), radius: 18, y: 8)

            Image(systemName: "building.columns.fill")
                .font(.system(size: 46, weight: .medium))
                .foregroundStyle(ColumnaPalette.onBronze)
        }
        .accessibilityHidden(true)
    }

    private func factRow(_ fact: (symbol: String, title: String, detail: String)) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: fact.symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(ColumnaPalette.bronzeDeep)
                .frame(width: 40, height: 40)
                .background(ColumnaPalette.bronze.opacity(0.16), in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(fact.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.ink)
                Text(fact.detail)
                    .font(.footnote)
                    .foregroundStyle(ColumnaPalette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct BreathingModifier: ViewModifier {
    let enabled: Bool

    func body(content: Content) -> some View {
        if enabled {
            content
                .phaseAnimator([false, true]) { view, expanded in
                    view
                        .scaleEffect(expanded ? 1.12 : 1.0)
                        .opacity(expanded ? 0.55 : 1.0)
                } animation: { _ in
                    .easeInOut(duration: 1.8)
                }
        } else {
            content
        }
    }
}

// MARK: - Step 2: Reading moment

private struct OnboardingMomentStep: View {
    @Binding var selection: String
    let onContinue: () -> Void

    @AppStorage(DailyReadingNotification.minutesKey) private var reminderMinutes =
        ReadingMoment.morning.defaultReminderMinutes
    @State private var showingTimeEditor = false
    @State private var isContinuing = false

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                Text("When will you sit down?")
                    .font(.title.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.ink)
                    .multilineTextAlignment(.center)
                Text("A fixed moment is what turns a reading into a habit. Nothing here is locked in.")
                    .font(.body)
                    .foregroundStyle(ColumnaPalette.inkMuted)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)

            VStack(spacing: 12) {
                ForEach(ReadingMoment.allCases) { moment in
                    MomentOption(
                        moment: moment,
                        isSelected: selection == moment.rawValue
                    ) {
                        ColumnaSound.tap.play()
                        if selection != moment.rawValue {
                            reminderMinutes = moment.defaultReminderMinutes
                        }
                        selection = moment.rawValue
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 28)

            if ReadingMoment(rawValue: selection) != nil {
                reminderCaption
                    .padding(.horizontal, 28)
                    .padding(.top, 16)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Spacer(minLength: 16)

            Button("Continue") {
                ColumnaSound.tap.play()
                isContinuing = true
                Task {
                    await DailyReadingNotification.requestAndSchedule(minutes: reminderMinutes)
                    isContinuing = false
                    onContinue()
                }
            }
            .buttonStyle(ColumnaPrimaryButtonStyle.onboarding)
            .disabled(ReadingMoment(rawValue: selection) == nil || isContinuing)
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .animation(.snappy(duration: 0.28), value: selection)
        .sheet(isPresented: $showingTimeEditor) {
            ReminderTimeEditorSheet(minutes: $reminderMinutes)
        }
    }

    private var reminderCaption: some View {
        HStack(spacing: 6) {
            Text("We'll notify you at \(DailyReadingNotification.formattedTime(reminderMinutes))")
                .foregroundStyle(ColumnaPalette.inkMuted)
            Button("Edit") {
                ColumnaSound.tap.play()
                showingTimeEditor = true
            }
            .buttonStyle(ColumnaTapHapticStyle())
            .fontWeight(.semibold)
            .foregroundStyle(ColumnaPalette.bronzeDeep)
        }
        .font(.footnote)
        .frame(maxWidth: .infinity)
    }
}

private struct MomentOption: View {
    let moment: ReadingMoment
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: moment.symbol)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(isSelected ? ColumnaPalette.onBronze : ColumnaPalette.bronzeDeep)
                    .frame(width: 44, height: 44)
                    .background(
                        isSelected ? ColumnaPalette.bronze : ColumnaPalette.bronze.opacity(0.16),
                        in: Circle()
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(moment.title)
                        .font(.headline)
                        .foregroundStyle(ColumnaPalette.ink)
                    Text(moment.detail)
                        .font(.footnote)
                        .foregroundStyle(ColumnaPalette.inkMuted)
                }

                Spacer(minLength: 0)

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? ColumnaPalette.bronzeDeep : ColumnaPalette.stone)
                    .contentTransition(.symbolEffect(.replace))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(isSelected ? ColumnaPalette.surface : ColumnaPalette.surface.opacity(0.6))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(
                        isSelected ? ColumnaPalette.bronze : ColumnaPalette.stone.opacity(0.6),
                        lineWidth: isSelected ? 2.25 : 1.25
                    )
            )
            .scaleEffect(isSelected ? 1.0 : 0.985)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isSelected)
        }
        .buttonStyle(ColumnaTapHapticStyle(feedback: .selection, dimsOnPress: false))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

#Preview {
    OnboardingView(hasSeenOnboarding: .constant(false))
        .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
