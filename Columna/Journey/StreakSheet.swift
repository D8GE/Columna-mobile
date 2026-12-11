import SwiftUI
import UIKit

struct StreakSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.prefersVerticalSheetChrome) private var prefersVerticalSheetChrome
    @AppStorage(ReadingStreak.completionDaysKey) private var completionDaysRaw = ""
    @State private var showingExplainer = false
    @State private var detent: PresentationDetent = .medium

    private var snapshot: ReadingStreak.Snapshot {
        ReadingStreak.snapshot(stored: completionDaysRaw)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Spacer(minLength: 12)

                Image(systemName: snapshot.count > 0 ? "flame.fill" : "flame")
                    .font(.system(size: 52, weight: .semibold))
                    .foregroundStyle(snapshot.count > 0 ? ColumnaPalette.bronze : ColumnaPalette.stone)
                    .symbolRenderingMode(.hierarchical)
                    .symbolEffect(.bounce, value: snapshot.count)

                Text("\(snapshot.count)")
                    .font(.system(size: 64, weight: .bold, design: .rounded))
                    .foregroundStyle(ColumnaPalette.ink)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(snapshot.count)))
                    .animation(.snappy(duration: 0.22), value: snapshot.count)

                Text(snapshot.count == 1 ? "day streak" : "days streak")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.inkMuted)

                StreakWeekStrip(completedDays: snapshot.completedDays)
                    .padding(.horizontal, 28)
                    .padding(.top, 12)

                Text(message)
                    .font(.body)
                    .foregroundStyle(ColumnaPalette.inkMuted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
                    .padding(.top, 8)

                Spacer(minLength: 12)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .navigationTitle("Streak")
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
        // Medium and large are both registered while the sheet is born.
        // The old code swapped a one-item detent set inside the same update
        // as the first push, so the presentation controller laid the explainer
        // out on the main thread and the navigation transition never started.
        .presentationDetents(
            prefersVerticalSheetChrome ? [.large] : [.medium, .large],
            selection: prefersVerticalSheetChrome ? .constant(.large) : $detent
        )
        .presentationBackground(ColumnaPalette.parchment)
        .presentationContentInteraction(.scrolls)
        .onChange(of: showingExplainer) { _, showing in
            guard !prefersVerticalSheetChrome else { return }
            scheduleDetent(showing ? .large : .medium)
        }
        .task {
            StreakExplainerWarmup.warm()
        }
    }

    /// The push commits on this turn. Resizing on the next turn keeps that
    /// transition intact instead of folding the sheet measurement into it.
    private func scheduleDetent(_ next: PresentationDetent) {
        DispatchQueue.main.async {
            guard detent != next else { return }
            withAnimation(.snappy(duration: 0.32)) {
                detent = next
            }
        }
    }

    private var message: String {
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

private struct StreakWeekStrip: View {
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

    var body: some View {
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
                .fill(ColumnaPalette.stoneMuted)
                .overlay(Circle().stroke(ColumnaPalette.stone.opacity(0.5), lineWidth: 1))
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

private struct StreakExplainerView: View {
    var body: some View {
        StreakExplainerContent()
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .navigationTitle("How it works")
            .navigationBarTitleDisplayMode(.inline)
    }
}

private struct StreakExplainerContent: View {
    fileprivate struct Rule {
        let symbol: String
        let title: String
        let detail: String
    }

    static let introduction = "The flame stays lit as long as you don't miss two days in a row."

    static let rules = [
        Rule(
            symbol: "checkmark.circle.fill",
            title: "A sitting counts",
            detail: "Finish the day's reading and that day adds one to your streak."
        ),
        Rule(
            symbol: "calendar",
            title: "One day off holds",
            detail: "Miss a single day and the flame stays lit. Come back the next day and it continues."
        ),
        Rule(
            symbol: "flame.fill",
            title: "Two days in a row puts it out",
            detail: "Skip a second day without a sitting in between and the streak goes out. The next sitting starts it again at one."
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
