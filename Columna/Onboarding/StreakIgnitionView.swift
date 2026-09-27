//
//  StreakIgnitionView.swift
//  Columna
//
//  The flame lighting. A staged sequence — ignite, roll the number, reveal the
//  week — with haptics on each beat. Used in onboarding and after a sitting
//  that extends the streak. When the reading was skipped the flame stays unlit
//  and the count stays at zero; nothing is celebrated that was not done.
//  Reduced Motion jumps straight to the resting state.
//

import SwiftUI

struct StreakIgnitionView: View {
    let isLit: Bool
    var streakCount: Int = 1
    var completedDays: [Date] = []
    var headline: String? = nil
    var message: String? = nil
    var buttonTitle: String = "Begin the journey"
    var playsButtonHaptic = false
    let onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: Phase = .idle
    /// Starts at yesterday's streak so the roll extends the existing count
    /// instead of counting up from zero. Day 1 still begins at 0.
    @State private var count: Int

    init(
        isLit: Bool,
        streakCount: Int = 1,
        completedDays: [Date] = [],
        headline: String? = nil,
        message: String? = nil,
        buttonTitle: String = "Begin the journey",
        playsButtonHaptic: Bool = false,
        onFinish: @escaping () -> Void
    ) {
        self.isLit = isLit
        self.streakCount = streakCount
        self.completedDays = completedDays
        self.headline = headline
        self.message = message
        self.buttonTitle = buttonTitle
        self.playsButtonHaptic = playsButtonHaptic
        self.onFinish = onFinish
        _count = State(initialValue: isLit ? max(streakCount - 1, 0) : 0)
    }

    private enum Phase: Int, Comparable {
        case idle, ignited, counted, weekShown, ready

        static func < (lhs: Phase, rhs: Phase) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 8)

            flame
                .frame(height: 220)

            counter
                .padding(.top, 4)

            WeekStrip(
                isLit: isLit,
                completedDays: completedDays,
                revealed: phase >= .weekShown,
                reduceMotion: reduceMotion
            )
                .padding(.horizontal, 28)
                .padding(.top, 30)

            VStack(spacing: 10) {
                Text(resolvedHeadline)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.ink)
                    .multilineTextAlignment(.center)
                Text(resolvedMessage)
                    .font(.body)
                    .foregroundStyle(ColumnaPalette.inkMuted)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 32)
            .padding(.top, 28)
            .opacity(phase >= .weekShown ? 1 : 0)
            .offset(y: phase >= .weekShown ? 0 : 12)
            .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.8), value: phase)

            Spacer(minLength: 16)

            Button(buttonTitle, action: onFinish)
                .buttonStyle(
                    ColumnaPrimaryButtonStyle(
                        pressHaptic: playsButtonHaptic ? .impact(weight: .medium, intensity: 1) : nil
                    )
                )
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
                .opacity(phase >= .ready ? 1 : 0)
                .disabled(phase < .ready)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.35), value: phase)
        }
        .sensoryFeedback(trigger: phase) { _, new in
            guard isLit else { return nil }
            switch new {
            case .ignited: return .impact(weight: .heavy)
            case .counted: return .success
            case .weekShown: return .impact(weight: .light)
            default: return nil
            }
        }
        .task { await runSequence() }
    }

    // MARK: Pieces

    private var flame: some View {
        ZStack {
            if isLit {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [ColumnaPalette.bronze.opacity(0.5), ColumnaPalette.bronze.opacity(0)],
                            center: .center,
                            startRadius: 10,
                            endRadius: 120
                        )
                    )
                    .frame(width: 240, height: 240)
                    .scaleEffect(phase >= .ignited ? 1 : 0.2)
                    .opacity(phase >= .ignited ? 1 : 0)

                if !reduceMotion && phase >= .ignited {
                    EmberField()
                        .frame(width: 160, height: 200)
                        .offset(y: -30)
                        .transition(.opacity)
                }
            }

            Image(systemName: "flame.fill")
                .font(.system(size: 108, weight: .semibold))
                .foregroundStyle(flameStyle)
                .shadow(color: isLit ? ColumnaPalette.bronze.opacity(0.55) : .clear, radius: 22, y: 8)
                .scaleEffect(phase >= .ignited ? 1 : 0.55)
                .opacity(phase >= .ignited ? 1 : 0.35)
                .rotationEffect(.degrees(phase == .ignited && isLit && !reduceMotion ? -3 : 0))
        }
        .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.55), value: phase)
        .accessibilityHidden(true)
    }

    private var flameStyle: AnyShapeStyle {
        if isLit {
            return AnyShapeStyle(
                LinearGradient(
                    colors: [ColumnaPalette.journeyHeader, ColumnaPalette.bronze, ColumnaPalette.bronzeDeep],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        }
        return AnyShapeStyle(ColumnaPalette.stone)
    }

    private var counter: some View {
        VStack(spacing: 2) {
            Text("\(count)")
                .font(.system(size: 84, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(isLit && count > 0 ? ColumnaPalette.bronzeDeep : ColumnaPalette.ink)
                .contentTransition(.numericText(value: Double(count)))
                .scaleEffect(phase == .counted && !reduceMotion ? 1.08 : 1)
                .animation(reduceMotion ? nil : .spring(duration: 0.55, bounce: 0.4), value: count)
                .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.5), value: phase)

            Text((isLit ? streakCount : count) == 1 ? "day streak" : "days streak")
                .font(.title3.weight(.semibold))
                .foregroundStyle(ColumnaPalette.inkMuted)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(count) \(count == 1 ? "day" : "days") streak")
    }

    private var resolvedHeadline: String {
        if let headline { return headline }
        if isLit {
            return streakCount <= 1 ? "Day 1 is done." : "The flame carries on."
        }
        return "Your flame is waiting."
    }

    private var resolvedMessage: String {
        if let message { return message }
        if isLit {
            if streakCount <= 1 {
                return "Day 2 is already unlocked if you want to keep going. Come back tomorrow and the flame carries on."
            }
            return "That's \(streakCount) days. Come back tomorrow and the flame grows."
        }
        return "Finish Day 1 from the Journey to light it. Each sitting unlocks the next."
    }

    // MARK: Sequence

    private func runSequence() async {
        if reduceMotion {
            count = isLit ? max(streakCount, 1) : 0
            phase = .ready
            return
        }

        try? await Task.sleep(for: .milliseconds(350))
        phase = .ignited

        if isLit {
            try? await Task.sleep(for: .milliseconds(650))
            phase = .counted
            count = max(streakCount, 1)
        }

        try? await Task.sleep(for: .milliseconds(isLit ? 700 : 450))
        phase = .weekShown

        try? await Task.sleep(for: .milliseconds(650))
        phase = .ready
    }
}

// MARK: - Week strip

/// Seven cells for the current week. Today either carries a check (lit) or an
/// empty ring (unlit); the rest are quiet stones. Cells fade up in order.
private struct WeekStrip: View {
    let isLit: Bool
    var completedDays: [Date] = []
    let revealed: Bool
    let reduceMotion: Bool

    private var calendar: Calendar { .current }

    private var weekdayOrder: [Int] {
        let first = calendar.firstWeekday
        return (0..<7).map { ((first - 1 + $0) % 7) + 1 }
    }

    private var todayWeekday: Int {
        calendar.component(.weekday, from: .now)
    }

    private var completedWeekdays: Set<Int> {
        if completedDays.isEmpty {
            return isLit ? [todayWeekday] : []
        }
        guard let week = calendar.dateInterval(of: .weekOfYear, for: .now) else {
            return isLit ? [todayWeekday] : []
        }
        return Set(completedDays.compactMap { date in
            guard week.contains(date) else { return nil }
            return calendar.component(.weekday, from: date)
        })
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(weekdayOrder.enumerated()), id: \.offset) { index, weekday in
                let isToday = weekday == todayWeekday
                let isComplete = completedWeekdays.contains(weekday)
                VStack(spacing: 8) {
                    Text(calendar.veryShortStandaloneWeekdaySymbols[weekday - 1])
                        .font(.caption.weight(isToday ? .bold : .semibold))
                        .foregroundStyle(isToday ? ColumnaPalette.ink : ColumnaPalette.inkMuted)

                    cell(isToday: isToday, isComplete: isComplete)
                }
                .frame(maxWidth: .infinity)
                .opacity(revealed ? 1 : 0)
                .offset(y: revealed ? 0 : 10)
                .animation(
                    reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.75).delay(Double(index) * 0.055),
                    value: revealed
                )
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(weekAccessibility)
    }

    @ViewBuilder
    private func cell(isToday: Bool, isComplete: Bool) -> some View {
        if isComplete {
            ZStack {
                Circle()
                    .fill(ColumnaPalette.bronze)
                    .shadow(color: ColumnaPalette.bronze.opacity(0.45), radius: 8, y: 3)
                Image(systemName: "checkmark")
                    .font(.system(size: 14, weight: .heavy))
                    .foregroundStyle(ColumnaPalette.onBronze)
            }
            .frame(width: 34, height: 34)
            .scaleEffect(revealed ? 1 : 0.4)
            .animation(
                reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.5).delay(0.4),
                value: revealed
            )
        } else if isToday {
            Circle()
                .stroke(ColumnaPalette.bronze, style: StrokeStyle(lineWidth: 2.5, dash: [4, 3]))
                .frame(width: 34, height: 34)
        } else {
            Circle()
                .fill(ColumnaPalette.stoneMuted)
                .overlay(Circle().stroke(ColumnaPalette.stone.opacity(0.5), lineWidth: 1))
                .frame(width: 34, height: 34)
        }
    }

    private var weekAccessibility: String {
        let done = completedWeekdays.count
        if done == 0 {
            return "This week: today not yet read."
        }
        if done == 1 && completedWeekdays.contains(todayWeekday) {
            return "This week: today complete."
        }
        return "This week: \(done) \(done == 1 ? "day" : "days") completed."
    }
}

// MARK: - Embers

/// A few embers drifting up from the flame. Deterministic per frame so it
/// never accumulates state; each ember loops on its own period.
private struct EmberField: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 40)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                for index in 0..<9 {
                    let seed = Double(index)
                    let period = 1.5 + (seed * 0.37).truncatingRemainder(dividingBy: 0.9)
                    let progress = ((time / period) + seed * 0.61).truncatingRemainder(dividingBy: 1)
                    let sway = sin(progress * .pi * 2 + seed) * (8 + seed * 2)
                    let x = size.width / 2 + sway + (seed - 4) * 9
                    let y = size.height * 0.62 - progress * size.height * 0.62
                    let radius = max(0.6, 3.2 - progress * 2.4)
                    let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)

                    ctx.opacity = (1 - progress) * 0.85
                    ctx.fill(Circle().path(in: rect), with: .color(ColumnaPalette.bronze))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

#Preview("Lit") {
    StreakIgnitionView(isLit: true) {}
        .background(ColumnaPalette.parchment)
}

#Preview("Extended") {
    StreakIgnitionView(
        isLit: true,
        streakCount: 4,
        buttonTitle: "Continue"
    ) {}
    .background(ColumnaPalette.parchment)
}

#Preview("Unlit") {
    StreakIgnitionView(isLit: false) {}
        .background(ColumnaPalette.parchment)
}
