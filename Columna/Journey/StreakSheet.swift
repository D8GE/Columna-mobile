import SwiftUI
import UIKit

struct StreakSheet: View {
    var onStartToday: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @AppStorage(ReadingStreak.completionDaysKey) private var completionDaysRaw = ""
    @AppStorage(ReadingXP.totalKey) private var totalXP = 0
    @AppStorage(JourneyProgress.completedDayKey) private var catechismCompletedDay = 0
    @AppStorage(BibleCourse.completedDayKey) private var bibleCompletedDay = 0
    @State private var showingExplainer = false

    private var snapshot: ReadingStreak.Snapshot {
        ReadingStreak.snapshot(stored: completionDaysRaw)
    }

    private var allTimeSittings: Int {
        let uniqueCompletedDays = Set(
            snapshot.completedDays.map { Calendar.current.startOfDay(for: $0) }
        ).count
        let courseSittings = max(catechismCompletedDay, 0) + max(bibleCompletedDay, 0)
        return max(courseSittings, uniqueCompletedDays)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    streakHero
                        .padding(.top, 8)
                        .padding(.bottom, 4)

                    if snapshot.isReturningAfterBreak {
                        StreakWelcomeBackCard(
                            totalSittings: allTimeSittings,
                            longestStreak: snapshot.longestStreak,
                            onStartToday: onStartToday
                        )
                    }

                    StreakWeekCard(completedDays: snapshot.completedDays)

                    ReadingProgressCard(
                        catechismCompletedDay: catechismCompletedDay,
                        bibleCompletedDay: bibleCompletedDay,
                        totalXP: totalXP
                    )
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .softTopScrollEdge()
            .scrollIndicators(.hidden)
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .navigationTitle("Your Progress")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                SheetDismissToolbarItem { dismiss() }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingExplainer = true
                    } label: {
                        Image(systemName: "info")
                    }
                    .accessibilityLabel("How it works")
                    .accessibilityHint("Opens an explanation of how the streak stays lit.")
                }
                .preferVerticalBar()
            }
            .navigationDestination(isPresented: $showingExplainer) {
                StreakExplainerView()
            }
        }
        .tint(ColumnaPalette.bronze)
        .presentationBackground(ColumnaPalette.parchment)
        .task {
            StreakExplainerWarmup.warm()
        }
    }

    private var flameColor: Color {
        if snapshot.count > 0 {
            return ColumnaPalette.bronze
        }
        if snapshot.isReturningAfterBreak {
            return ColumnaPalette.bronze.opacity(0.65)
        }
        return ColumnaPalette.stone
    }

    private var streakHero: some View {
        VStack(spacing: 10) {
            Image(systemName: snapshot.count > 0 ? "flame.fill" : "flame")
                .font(.system(size: 48, weight: .semibold))
                .foregroundStyle(flameColor)
                .symbolRenderingMode(.hierarchical)
                .symbolEffect(.bounce, value: snapshot.count)
                .accessibilityHidden(true)

            VStack(spacing: 2) {
                Text("\(snapshot.count)")
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .foregroundStyle(ColumnaPalette.ink)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(snapshot.count)))
                    .animation(.snappy(duration: 0.22), value: snapshot.count)

                Text("day streak")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.inkMuted)
            }

            Text(message)
                .font(.subheadline)
                .foregroundStyle(ColumnaPalette.inkMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var message: String {
        if snapshot.isReturningAfterBreak {
            return "A few days away doesn't erase what you've read."
        }
        if snapshot.count == 0 {
            return "Finish a sitting today to light the flame."
        }
        if snapshot.completedToday {
            return "Return tomorrow and the flame carries on."
        }
        if snapshot.isInGracePeriod {
            return "You missed yesterday. Finish today's sitting — never miss twice."
        }
        return "Read a little today to keep the fire going."
    }
}

private struct StreakWelcomeBackCard: View {
    let totalSittings: Int
    let longestStreak: Int
    let onStartToday: (() -> Void)?

    private var promptText: String {
        let unit = totalSittings == 1 ? "sitting" : "sittings"
        return "You've finished \(totalSittings) \(unit) so far. Ready to light the flame again?"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: "sun.max.fill")
                    .font(.body.weight(.bold))
                    .foregroundStyle(ColumnaPalette.bronzeDeep)
                    .frame(width: 40, height: 40)
                    .background(ColumnaPalette.bronze.opacity(0.18), in: Circle())
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text("WELCOME BACK")
                        .font(.caption.weight(.bold))
                        .tracking(1.0)
                        .foregroundStyle(ColumnaPalette.bronzeDeep)

                    Text("Your reading stays with you")
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .foregroundStyle(ColumnaPalette.ink)
                }
            }
            .accessibilityElement(children: .combine)

            Text(promptText)
                .font(.subheadline)
                .foregroundStyle(ColumnaPalette.inkMuted)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                statTile(
                    value: "\(totalSittings)",
                    label: totalSittings == 1 ? "Total sitting" : "Total sittings",
                    accessibilityLabel: "\(totalSittings) all-time \(totalSittings == 1 ? "sitting" : "sittings") completed."
                )

                statTile(
                    value: "\(longestStreak) \(longestStreak == 1 ? "day" : "days")",
                    label: "Longest streak",
                    accessibilityLabel: "Longest streak: \(longestStreak) \(longestStreak == 1 ? "day" : "days")."
                )
            }

            if let onStartToday {
                Button("Start today's reading", action: onStartToday)
                    .buttonStyle(ColumnaPrimaryButtonStyle())
                    .accessibilityHint("Closes this sheet and opens today's reading sitting.")
            }
        }
        .padding(16)
        .progressCardSurface()
    }

    private func statTile(value: String, label: String, accessibilityLabel: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.system(.title3, design: .rounded).weight(.heavy))
                .foregroundStyle(ColumnaPalette.ink)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.85)

            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(ColumnaPalette.inkMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(ColumnaPalette.parchment)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(ColumnaPalette.stone.opacity(0.55), lineWidth: 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }
}

private struct StreakWeekCard: View {
    let completedDays: [Date]

    private var calendar: Calendar { .current }

    private var weekdayOrder: [Int] {
        let first = calendar.firstWeekday
        return (0..<7).map { ((first - 1 + $0) % 7) + 1 }
    }

    private var todayWeekday: Int {
        calendar.component(.weekday, from: .now)
    }

    private var completedWeekdays: Set<Int> {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: .now) else { return [] }
        return Set(completedDays.compactMap { date in
            guard week.contains(date) else { return nil }
            return calendar.component(.weekday, from: date)
        })
    }

    private var weekCountLabel: String {
        let done = completedWeekdays.count
        if done == 7 { return "Every day" }
        return "\(done) of 7 days"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("THIS WEEK")
                    .font(.caption.weight(.bold))
                    .tracking(1.0)
                    .foregroundStyle(ColumnaPalette.bronzeDeep)

                Spacer(minLength: 8)

                Text(weekCountLabel)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(completedWeekdays.count == 7 ? ColumnaPalette.completed : ColumnaPalette.inkMuted)
                    .monospacedDigit()
            }

            HStack(spacing: 0) {
                ForEach(Array(weekdayOrder.enumerated()), id: \.offset) { _, weekday in
                    let isToday = weekday == todayWeekday
                    let isComplete = completedWeekdays.contains(weekday)
                    VStack(spacing: 8) {
                        Text(calendar.veryShortStandaloneWeekdaySymbols[weekday - 1])
                            .font(.caption.weight(isToday ? .bold : .semibold))
                            .foregroundStyle(isToday ? ColumnaPalette.ink : ColumnaPalette.inkMuted)

                        cell(isToday: isToday, isComplete: isComplete)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .progressCardSurface()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(weekAccessibility)
    }

    @ViewBuilder
    private func cell(isToday: Bool, isComplete: Bool) -> some View {
        if isComplete {
            ZStack {
                Circle()
                    .fill(ColumnaPalette.bronze)
                Image(systemName: "checkmark")
                    .font(.system(size: 14, weight: .heavy))
                    .foregroundStyle(ColumnaPalette.onBronze)
            }
            .frame(width: 34, height: 34)
        } else if isToday {
            Circle()
                .stroke(ColumnaPalette.bronze, style: StrokeStyle(lineWidth: 2.5, dash: [4, 3]))
                .frame(width: 34, height: 34)
        } else {
            Circle()
                .fill(ColumnaPalette.parchment)
                .overlay(Circle().stroke(ColumnaPalette.stone.opacity(0.6), lineWidth: 1))
                .frame(width: 34, height: 34)
        }
    }

    private var weekAccessibility: String {
        let done = completedWeekdays.count
        if done == 0 {
            return "This week: no sittings completed yet."
        }
        return "This week: \(done) \(done == 1 ? "day" : "days") completed."
    }
}

private struct ReadingProgressCard: View {
    let catechismCompletedDay: Int
    let bibleCompletedDay: Int
    let totalXP: Int

    @State private var focusedText: ReadingText

    init(
        catechismCompletedDay: Int,
        bibleCompletedDay: Int,
        totalXP: Int
    ) {
        self.catechismCompletedDay = catechismCompletedDay
        self.bibleCompletedDay = bibleCompletedDay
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

    private var percent: Int {
        guard totalSittings > 0 else { return 0 }
        if completedSittings >= totalSittings { return 100 }
        if completedSittings <= 0 { return 0 }
        return min(99, max(1, Int((fraction * 100).rounded())))
    }

    private var trackTint: Color {
        completedSittings >= totalSittings ? ColumnaPalette.completed : ColumnaPalette.bronze
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 16) {
                ProgressJourneyPicker(selection: $focusedText)

                HStack(alignment: .center, spacing: 14) {
                    Image(systemName: focusedText.symbol)
                        .font(.body.weight(.bold))
                        .foregroundStyle(ColumnaPalette.bronzeDeep)
                        .frame(width: 40, height: 40)
                        .background(ColumnaPalette.bronze.opacity(0.18), in: Circle())
                        .contentTransition(.symbolEffect(.replace))
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(focusedText.title.uppercased())
                            .font(.caption.weight(.bold))
                            .tracking(1.0)
                            .foregroundStyle(ColumnaPalette.bronzeDeep)
                            .contentTransition(.opacity)
                            .animation(.snappy(duration: 0.22), value: focusedText)

                        Text("\(completedSittings) of \(totalSittings) sittings")
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .foregroundStyle(ColumnaPalette.ink)
                            .monospacedDigit()
                            .contentTransition(.numericText(value: Double(completedSittings)))
                            .animation(.snappy(duration: 0.22), value: completedSittings)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Text("\(percent)%")
                        .font(.system(.title3, design: .rounded).weight(.heavy))
                        .foregroundStyle(completedSittings >= totalSittings ? ColumnaPalette.completed : ColumnaPalette.bronzeDeep)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(percent)))
                        .animation(.snappy(duration: 0.22), value: percent)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(
                    "\(focusedText.title): \(completedSittings) of \(totalSittings) sittings finished, \(percent) percent complete."
                )

                progressTrack
                    .accessibilityHidden(true)
            }
            .padding(16)

            Rectangle()
                .fill(ColumnaPalette.stone.opacity(0.6))
                .frame(height: 1)
                .padding(.leading, 70)

            HStack(alignment: .center, spacing: 14) {
                Image(systemName: "star.fill")
                    .font(.body.weight(.bold))
                    .foregroundStyle(ColumnaPalette.bronzeDeep)
                    .frame(width: 40, height: 40)
                    .background(ColumnaPalette.bronze.opacity(0.18), in: Circle())
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text("TOTAL XP")
                        .font(.caption.weight(.bold))
                        .tracking(1.0)
                        .foregroundStyle(ColumnaPalette.bronzeDeep)
                    Text("Across all sittings")
                        .font(.subheadline)
                        .foregroundStyle(ColumnaPalette.inkMuted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Text("\(totalXP)")
                    .font(.system(.title3, design: .rounded).weight(.heavy))
                    .foregroundStyle(ColumnaPalette.ink)
                    .monospacedDigit()
            }
            .padding(16)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(totalXP) total XP across all sittings.")
        }
        .progressCardSurface()
    }

    private var progressTrack: some View {
        Capsule(style: .continuous)
            .fill(ColumnaPalette.stone.opacity(0.45))
            .frame(height: 10)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule(style: .continuous)
                        .fill(trackTint)
                        .frame(width: max(proxy.size.width * fraction, fraction > 0 ? 10 : 0))
                        .animation(.snappy(duration: 0.3), value: fraction)
                }
            }
    }
}

private struct ProgressJourneyPicker: View {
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
                        .tracking(1.0)
                        .textCase(.uppercase)
                        .foregroundStyle(
                            selection == text
                                ? ColumnaPalette.onBronze
                                : ColumnaPalette.inkMuted
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background {
                            if selection == text {
                                Capsule(style: .continuous)
                                    .fill(ColumnaPalette.bronzeDeep)
                            }
                        }
                        .contentShape(Capsule(style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(text.title)
                .accessibilityAddTraits(selection == text ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(4)
        .background(ColumnaPalette.parchment, in: Capsule(style: .continuous))
        .overlay(
            Capsule(style: .continuous)
                .stroke(ColumnaPalette.stone.opacity(0.55), lineWidth: 1)
        )
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.selection, trigger: selection)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Journey progress")
        .accessibilityHint("Shows Catechism or Bible progress without changing your reading path.")
    }
}

private extension View {
    func progressCardSurface() -> some View {
        background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(ColumnaPalette.parchmentDeep)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(ColumnaPalette.stone, lineWidth: 1.5)
        )
        .padding(.bottom, 4)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(ColumnaPalette.stone)
        )
    }
}

private struct StreakExplainerView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        StreakExplainerContent()
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .navigationTitle("How it works")
            .navigationBarTitleDisplayMode(.inline)
            // iOS 26 keeps the system back chevron monochrome; match the
            // bronze tint used by the streak sheet's Done control instead.
            .navigationBarBackButtonHidden()
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Label("Back", systemImage: "chevron.backward")
                    }
                }
                .preferVerticalBar()
            }
    }
}

private struct StreakExplainerContent: View {
    fileprivate struct Rule {
        let symbol: String
        let title: String
        let detail: String
    }

    static let introduction = "Keep your streak alive by showing up every day, and never miss two in a row."

    static let rules = [
        Rule(
            symbol: "checkmark.circle.fill",
            title: "Extend your streak daily",
            detail: "Finish a sitting each day to add to your streak and keep your habit growing."
        ),
        Rule(
            symbol: "calendar",
            title: "One missed day is forgiven",
            detail: "Life happens. Miss a single day and your streak stays alive. Show up the next day to keep it going."
        ),
        Rule(
            symbol: "flame.fill",
            title: "Two missed days resets it",
            detail: "Miss two days in a row and the flame goes out. Your next sitting lights it back up at Day 1."
        ),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(Self.introduction)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: 10) {
                    ForEach(Array(Self.rules.enumerated()), id: \.offset) { _, rule in
                        ruleRow(symbol: rule.symbol, title: rule.title, detail: rule.detail)
                    }
                }
            }
            .padding(24)
        }
    }

    private func ruleRow(symbol: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(ColumnaPalette.bronze)
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.ink)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(ColumnaPalette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(ColumnaPalette.surface)
        )
        .accessibilityElement(children: .combine)
    }
}

/// Pays the explainer's one-time text and symbol cost while the streak sheet
/// is idle, so the first info tap is not the first time those caches are filled.
private enum StreakExplainerWarmup {
    private static let lock = NSLock()
    private static var didStart = false

    static func warm() {
        lock.lock()
        let start = !didStart
        if start { didStart = true }
        lock.unlock()
        guard start else { return }

        let texts = [StreakExplainerContent.introduction]
            + StreakExplainerContent.rules.flatMap { [$0.title, $0.detail] }
        let symbols = StreakExplainerContent.rules.map(\.symbol)

        DispatchQueue.global(qos: .userInitiated).async {
            // A phone-width and a half-screen Duo width. The exact break
            // doesn't matter; this loads the fonts and the line breaker.
            for width in [320.0, 390.0, 430.0] {
                measure(texts, width: width)
            }
            DispatchQueue.main.async {
                prepareSymbols(symbols)
            }
        }
    }

    private static func measure(_ texts: [String], width: CGFloat) {
        let fonts = [UIFont.TextStyle.title3, .subheadline].map {
            UIFont.preferredFont(forTextStyle: $0)
        }
        let bounds = CGSize(width: max(1, width - 48), height: .greatestFiniteMagnitude)
        for font in fonts {
            let attributes: [NSAttributedString.Key: Any] = [.font: font]
            for text in texts {
                _ = (text as NSString).boundingRect(
                    with: bounds,
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: attributes,
                    context: nil
                )
            }
        }
    }

    private static func prepareSymbols(_ names: [String]) {
        let configuration = UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold)
        for name in names {
            _ = UIImage(systemName: name, withConfiguration: configuration)
        }
    }
}

#Preview {
    StreakSheet()
}

#Preview("How it works") {
    NavigationStack {
        StreakExplainerView()
    }
    .tint(ColumnaPalette.bronze)
}

#Preview("Welcome back card") {
    StreakWelcomeBackCard(
        totalSittings: 24,
        longestStreak: 11,
        onStartToday: {}
    )
    .padding(20)
    .background(ColumnaPalette.parchment)
}
