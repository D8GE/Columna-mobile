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
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var phase: Phase = .idle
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
        DuoStreakContainer { verticalBars in
            streakScreen(verticalBars: verticalBars)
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

    private func streakScreen(verticalBars: Bool) -> some View {
        let layout = StreakLayout.choosing(
            verticalBars: verticalBars,
            verticalSizeClass: verticalSizeClass
        )
        return VStack(spacing: 0) {
            GeometryReader { geo in
                ScrollView {
                    streakContent(layout: layout)
                        .frame(maxWidth: .infinity, minHeight: geo.size.height)
                }
                .scrollIndicators(.hidden)
            }

            Button(buttonTitle, action: onFinish)
                .buttonStyle(
                    ColumnaPrimaryButtonStyle(
                        pressHaptic: playsButtonHaptic ? .impact(weight: .medium, intensity: 1) : nil
                    )
                )
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, layout.buttonBottom)
                .opacity(phase >= .ready ? 1 : 0)
                .disabled(phase < .ready)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.35), value: phase)
        }
    }

    private func streakContent(layout: StreakLayout) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: layout.topSpacer)

            if layout.placesDetailsBesideHero {
                HStack(alignment: .center, spacing: 20) {
                    VStack(spacing: 0) {
                        flame(layout: layout)
                            .frame(height: layout.flameHeight)

                        counter(layout: layout)
                            .padding(.top, layout.counterTop)
                    }
                    .frame(maxWidth: .infinity)

                    VStack(spacing: 0) {
                        WeekStrip(
                            isLit: isLit,
                            completedDays: completedDays,
                            revealed: phase >= .weekShown,
                            reduceMotion: reduceMotion,
                            cellDiameter: layout.weekCellDiameter
                        )

                        copyBlock(layout: layout)
                            .padding(.horizontal, layout.copyHorizontal)
                            .padding(.top, layout.copyTop)
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 20)
            } else {
                flame(layout: layout)
                    .frame(height: layout.flameHeight)

                counter(layout: layout)
                    .padding(.top, layout.counterTop)

                WeekStrip(
                    isLit: isLit,
                    completedDays: completedDays,
                    revealed: phase >= .weekShown,
                    reduceMotion: reduceMotion,
                    cellDiameter: layout.weekCellDiameter
                )
                    .padding(.horizontal, layout.weekHorizontal)
                    .padding(.top, layout.weekTop)

                copyBlock(layout: layout)
                    .padding(.horizontal, layout.copyHorizontal)
                    .padding(.top, layout.copyTop)
            }

            Spacer(minLength: layout.bottomSpacer)
        }
    }

    private func copyBlock(layout: StreakLayout) -> some View {
        VStack(spacing: layout.copySpacing) {
            Text(resolvedHeadline)
                .font(layout.headlineFont)
                .foregroundStyle(ColumnaPalette.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(resolvedMessage)
                .font(layout.messageFont)
                .foregroundStyle(ColumnaPalette.inkMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .opacity(phase >= .weekShown ? 1 : 0)
        .offset(y: phase >= .weekShown ? 0 : 12)
        .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.8), value: phase)
    }

    private func flame(layout: StreakLayout) -> some View {
        ZStack {
            if isLit {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [ColumnaPalette.bronze.opacity(0.5), ColumnaPalette.bronze.opacity(0)],
                            center: .center,
                            startRadius: 10,
                            endRadius: layout.glowEndRadius
                        )
                    )
                    .frame(width: layout.glowSize, height: layout.glowSize)
                    .scaleEffect(phase >= .ignited ? 1 : 0.2)
                    .opacity(phase >= .ignited ? 1 : 0)

                if !reduceMotion && phase >= .ignited {
                    EmberField()
                        .frame(width: layout.emberWidth, height: layout.emberHeight)
                        .offset(y: layout.emberOffsetY)
                        .transition(.opacity)
                }
            }

            Image(systemName: "flame.fill")
                .font(.system(size: layout.flameIconSize, weight: .semibold))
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

    private func counter(layout: StreakLayout) -> some View {
        VStack(spacing: 2) {
            Text("\(count)")
                .font(.system(size: layout.counterSize, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(isLit && count > 0 ? ColumnaPalette.bronzeDeep : ColumnaPalette.ink)
                .contentTransition(.numericText(value: Double(count)))
                .scaleEffect(phase == .counted && !reduceMotion ? 1.08 : 1)
                .animation(reduceMotion ? nil : .spring(duration: 0.55, bounce: 0.4), value: count)
                .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.5), value: phase)

            Text("day streak")
                .font(layout.counterLabelFont)
                .foregroundStyle(ColumnaPalette.inkMuted)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(count) day streak")
    }

    private var resolvedHeadline: String {
        if let headline { return headline }
        if isLit {
            return streakCount <= 1 ? "You lit the flame!" : "Streak extended!"
        }
        return "Ready to start your streak?"
    }

    private var resolvedMessage: String {
        if let message { return message }
        if isLit {
            if streakCount <= 1 {
                return "Every great habit starts with Day 1. Come back tomorrow to make it 2."
            }
            return "That's \(streakCount) days in a row. Come back tomorrow to keep it alive."
        }
        return "Finish your first sitting on the Journey to light it up."
    }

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

private struct WeekStrip: View {
    let isLit: Bool
    var completedDays: [Date] = []
    let revealed: Bool
    let reduceMotion: Bool
    var cellDiameter: CGFloat = 34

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
        let diameter = cellDiameter
        let lipDepth: CGFloat = 3

        Group {
            if isComplete {
                ZStack(alignment: .top) {
                    Circle()
                        .fill(ColumnaPalette.bronzeEdge)
                        .frame(width: diameter, height: diameter)
                        .offset(y: lipDepth)

                    ZStack {
                        Circle()
                            .fill(ColumnaPalette.bronzeDeep)
                        Image(systemName: "checkmark")
                            .font(.system(size: diameter * 0.41, weight: .heavy))
                            .foregroundStyle(ColumnaPalette.onBronze)
                    }
                    .frame(width: diameter, height: diameter)
                }
                .scaleEffect(revealed ? 1 : 0.4)
                .animation(
                    reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.5).delay(0.4),
                    value: revealed
                )
            } else if isToday {
                Circle()
                    .stroke(ColumnaPalette.bronze, style: StrokeStyle(lineWidth: 2.5, dash: [4, 3]))
                    .frame(width: diameter, height: diameter)
            } else {
                Circle()
                    .fill(ColumnaPalette.stoneMuted)
                    .overlay(Circle().stroke(ColumnaPalette.stone.opacity(0.5), lineWidth: 1))
                    .frame(width: diameter, height: diameter)
            }
        }
        .frame(width: diameter, height: diameter + lipDepth, alignment: .top)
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

/// Streak-ignition metrics. `.duo` and `.duoShort` apply only when iPhone Duo
/// reports a vertical bar; other phones keep `.standard`.
private struct StreakLayout {
    var flameHeight: CGFloat
    var glowSize: CGFloat
    var glowEndRadius: CGFloat
    var emberWidth: CGFloat
    var emberHeight: CGFloat
    var emberOffsetY: CGFloat
    var flameIconSize: CGFloat
    var counterSize: CGFloat
    var counterTop: CGFloat
    var counterLabelFont: Font
    var weekTop: CGFloat
    var weekHorizontal: CGFloat
    var weekCellDiameter: CGFloat
    var copyTop: CGFloat
    var copySpacing: CGFloat
    var copyHorizontal: CGFloat
    var headlineFont: Font
    var messageFont: Font
    var topSpacer: CGFloat
    var bottomSpacer: CGFloat
    var buttonBottom: CGFloat
    var placesDetailsBesideHero: Bool

    static let standard = StreakLayout(
        flameHeight: 220,
        glowSize: 240,
        glowEndRadius: 120,
        emberWidth: 160,
        emberHeight: 200,
        emberOffsetY: -30,
        flameIconSize: 108,
        counterSize: 84,
        counterTop: 4,
        counterLabelFont: .title3.weight(.semibold),
        weekTop: 30,
        weekHorizontal: 28,
        weekCellDiameter: 34,
        copyTop: 28,
        copySpacing: 10,
        copyHorizontal: 32,
        headlineFont: .title2.weight(.semibold),
        messageFont: .body,
        topSpacer: 8,
        bottomSpacer: 16,
        buttonBottom: 24,
        placesDetailsBesideHero: false
    )

    /// Regular-height Duo poses. Tighter hero and vertical gaps keep the message fully visible.
    static let duo = StreakLayout(
        flameHeight: 148,
        glowSize: 168,
        glowEndRadius: 84,
        emberWidth: 120,
        emberHeight: 144,
        emberOffsetY: -22,
        flameIconSize: 76,
        counterSize: 64,
        counterTop: 2,
        counterLabelFont: .headline.weight(.semibold),
        weekTop: 18,
        weekHorizontal: 24,
        weekCellDiameter: 30,
        copyTop: 18,
        copySpacing: 6,
        copyHorizontal: 24,
        headlineFont: .title3.weight(.semibold),
        messageFont: .subheadline,
        topSpacer: 4,
        bottomSpacer: 10,
        buttonBottom: 16,
        placesDetailsBesideHero: false
    )

    /// Compact-height Duo poses. The flame + counter and week + message sit side by side.
    static let duoShort = StreakLayout(
        flameHeight: 108,
        glowSize: 128,
        glowEndRadius: 64,
        emberWidth: 96,
        emberHeight: 108,
        emberOffsetY: -16,
        flameIconSize: 58,
        counterSize: 48,
        counterTop: 0,
        counterLabelFont: .subheadline.weight(.semibold),
        weekTop: 0,
        weekHorizontal: 0,
        weekCellDiameter: 28,
        copyTop: 14,
        copySpacing: 6,
        copyHorizontal: 8,
        headlineFont: .title3.weight(.semibold),
        messageFont: .subheadline,
        topSpacer: 4,
        bottomSpacer: 8,
        buttonBottom: 12,
        placesDetailsBesideHero: true
    )

    static func choosing(verticalBars: Bool, verticalSizeClass: UserInterfaceSizeClass?) -> StreakLayout {
        guard verticalBars else { return .standard }
        if verticalSizeClass == .compact { return .duoShort }
        return .duo
    }
}

/// `toolbarVerticalEdge` is set only when bars can sit on a vertical axis.
private struct DuoStreakContainer<Content: View>: View {
    @ViewBuilder var content: (Bool) -> Content

    var body: some View {
        if #available(iOS 27.1, *) {
            DuoStreakBarsReader(content: content)
        } else {
            content(false)
        }
    }
}

@available(iOS 27.1, *)
private struct DuoStreakBarsReader<Content: View>: View {
    @Environment(\.toolbarVerticalEdge) private var toolbarVerticalEdge
    @ViewBuilder var content: (Bool) -> Content

    var body: some View {
        content(toolbarVerticalEdge != nil)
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
