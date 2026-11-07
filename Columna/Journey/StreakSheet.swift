import SwiftUI

struct StreakSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(ReadingStreak.completionDaysKey) private var completionDaysRaw = ""
    @State private var showingExplainer = false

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
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingExplainer = true
                    } label: {
                        Image(systemName: "eye")
                    }
                    .accessibilityLabel("How streaks work")
                    .accessibilityHint("Opens an explanation of how the streak stays lit.")
                }
            }
            .navigationDestination(isPresented: $showingExplainer) {
                StreakExplainerView()
            }
        }
        .tint(ColumnaPalette.bronze)
        .presentationDetents(showingExplainer ? [.large] : [.medium])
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
                    .shadow(color: ColumnaPalette.bronze.opacity(0.45), radius: 8, y: 3)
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
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("The flame stays lit as long as you don't miss two days in a row.")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: 10) {
                    ruleRow(
                        symbol: "checkmark.circle.fill",
                        title: "A sitting counts",
                        detail: "Finish the day's reading and that day adds one to your streak."
                    )
                    ruleRow(
                        symbol: "calendar",
                        title: "One day off holds",
                        detail: "Miss a single day and the flame stays lit. Come back the next day and it continues."
                    )
                    ruleRow(
                        symbol: "flame.fill",
                        title: "Two days in a row puts it out",
                        detail: "Skip a second day without a sitting in between and the streak goes out. The next sitting starts it again at one."
                    )
                }
            }
            .padding(24)
        }
        .background(ColumnaPalette.parchment.ignoresSafeArea())
        .navigationTitle("How it works")
        .navigationBarTitleDisplayMode(.inline)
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

#Preview {
    StreakSheet()
}

#Preview("How it works") {
    NavigationStack {
        StreakExplainerView()
    }
    .tint(ColumnaPalette.bronze)
}
