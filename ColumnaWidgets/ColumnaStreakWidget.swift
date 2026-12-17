import SwiftUI
import WidgetKit

struct ColumnaStreakEntry: TimelineEntry {
    let date: Date
    let state: ColumnaWidgetState
}

struct ColumnaStreakTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> ColumnaStreakEntry {
        ColumnaStreakEntry(
            date: .now,
            state: ColumnaWidgetState(
                count: 7,
                flameState: .lit,
                todayReadingTitle: "I Believe in God",
                courseTitle: "Catechism",
                dayNumber: 7
            )
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (ColumnaStreakEntry) -> Void) {
        if context.isPreview, ColumnaWidgetStore.load() == nil {
            completion(placeholder(in: context))
            return
        }
        let now = Date.now
        let snapshot = ColumnaWidgetStore.load() ?? .placeholder
        completion(ColumnaStreakEntry(date: now, state: snapshot.resolvedState(at: now)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ColumnaStreakEntry>) -> Void) {
        let now = Date.now
        let calendar = Calendar.current
        let snapshot = ColumnaWidgetStore.load() ?? .placeholder
        let entries = ColumnaWidgetSnapshot.timelineDates(from: now, calendar: calendar).map { date in
            ColumnaStreakEntry(
                date: date,
                state: snapshot.resolvedState(at: date, calendar: calendar)
            )
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct ColumnaStreakWidget: Widget {
    static let kind = "ColumnaStreakWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: ColumnaStreakTimelineProvider()) { entry in
            ColumnaStreakWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Reading Streak")
        .description("Track your daily reading flame and jump straight into today’s sitting.")
        .supportedFamilies([
            .systemSmall,
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline,
        ])
    }
}

struct ColumnaStreakWidgetEntryView: View {
    let entry: ColumnaStreakEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                HomeScreenStreakWidgetView(state: entry.state)
            case .accessoryCircular:
                LockScreenCircularStreakView(state: entry.state)
            case .accessoryRectangular:
                LockScreenRectangularStreakView(state: entry.state)
            case .accessoryInline:
                LockScreenInlineStreakView(state: entry.state)
            default:
                HomeScreenStreakWidgetView(state: entry.state)
            }
        }
        .widgetURL(ColumnaWidgetDeepLink.startReadingURL)
        .containerBackground(for: .widget) {
            if family == .systemSmall && renderingMode == .fullColor {
                ColumnaWidgetPalette.parchment
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.state.accessibilitySummary)
    }
}

// MARK: - Home Screen Widget (.systemSmall)

private struct HomeScreenStreakWidgetView: View {
    let state: ColumnaWidgetState
    @Environment(\.widgetRenderingMode) private var renderingMode

    private var isFullColor: Bool {
        renderingMode == .fullColor
    }

    var body: some View {
        VStack(spacing: 0) {
            flameMedallion

            Spacer(minLength: 4)

            VStack(spacing: -2) {
                Text("\(state.count)")
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .foregroundStyle(ColumnaWidgetPalette.ink)
                    .monospacedDigit()
                    .minimumScaleFactor(0.75)
                    .lineLimit(1)
                    .widgetAccentable()

                Text("day streak")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ColumnaWidgetPalette.inkMuted)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            statusBadge
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var flameMedallion: some View {
        ZStack {
            switch state.flameState {
            case .lit:
                Circle()
                    .fill(ColumnaWidgetPalette.bronze.opacity(isFullColor ? 0.20 : 0.14))
                Image(systemName: "flame.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(ColumnaWidgetPalette.bronze)
                    .symbolRenderingMode(.hierarchical)
                    .widgetAccentable()

            case .grace:
                Circle()
                    .fill(ColumnaWidgetPalette.bronze.opacity(isFullColor ? 0.14 : 0.10))
                Circle()
                    .strokeBorder(
                        ColumnaWidgetPalette.bronze,
                        style: StrokeStyle(lineWidth: 1.75, dash: [3.5, 2.5])
                    )
                Image(systemName: "flame.fill")
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(ColumnaWidgetPalette.bronzeDeep)
                    .symbolRenderingMode(.hierarchical)
                    .widgetAccentable()

            case .waiting:
                Circle()
                    .fill(ColumnaWidgetPalette.parchmentDeep)
                Circle()
                    .strokeBorder(
                        ColumnaWidgetPalette.stone,
                        style: StrokeStyle(lineWidth: 1.5, dash: [3.5, 2.5])
                    )
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(ColumnaWidgetPalette.inkMuted)

            case .unlit:
                Circle()
                    .fill(ColumnaWidgetPalette.parchmentDeep)
                Circle()
                    .strokeBorder(ColumnaWidgetPalette.stone.opacity(0.75), lineWidth: 1)
                Image(systemName: "flame")
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(ColumnaWidgetPalette.stone)
            }
        }
        .frame(width: 44, height: 44)
    }

    private var statusBadge: some View {
        HStack(spacing: 4) {
            Image(systemName: statusIcon)
                .font(.system(size: 10, weight: .bold))
            Text(statusText)
                .font(.caption2.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .foregroundStyle(statusColor)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            Capsule(style: .continuous)
                .fill(statusBackground)
        )
        .overlay(
            Capsule(style: .continuous)
                .stroke(statusBorder, lineWidth: 1)
        )
    }

    private var statusIcon: String {
        switch state.flameState {
        case .lit:
            "checkmark.circle.fill"
        case .waiting:
            "clock.fill"
        case .grace:
            "exclamationmark.triangle.fill"
        case .unlit:
            "flame"
        }
    }

    private var statusText: String {
        switch state.flameState {
        case .lit:
            "Extended today"
        case .waiting:
            "Not extended"
        case .grace:
            "Grace day"
        case .unlit:
            "Start today"
        }
    }

    private var statusColor: Color {
        switch state.flameState {
        case .lit:
            ColumnaWidgetPalette.completed
        case .grace:
            ColumnaWidgetPalette.bronzeDeep
        case .waiting, .unlit:
            ColumnaWidgetPalette.inkMuted
        }
    }

    private var statusBackground: Color {
        guard isFullColor else { return Color.primary.opacity(0.08) }
        switch state.flameState {
        case .lit:
            return ColumnaWidgetPalette.completed.opacity(0.14)
        case .grace:
            return ColumnaWidgetPalette.bronze.opacity(0.18)
        case .waiting, .unlit:
            return ColumnaWidgetPalette.parchmentDeep
        }
    }

    private var statusBorder: Color {
        guard isFullColor else { return Color.primary.opacity(0.16) }
        switch state.flameState {
        case .lit:
            return ColumnaWidgetPalette.completed.opacity(0.28)
        case .grace:
            return ColumnaWidgetPalette.bronze.opacity(0.45)
        case .waiting, .unlit:
            return ColumnaWidgetPalette.stone.opacity(0.65)
        }
    }
}

// MARK: - Lock Screen Widgets

private struct LockScreenCircularStreakView: View {
    let state: ColumnaWidgetState

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()

            if state.flameState == .grace {
                Circle()
                    .strokeBorder(
                        style: StrokeStyle(lineWidth: 1.5, dash: [3, 2.5])
                    )
                    .opacity(0.85)
            }

            VStack(spacing: 1) {
                Image(systemName: state.flameState.lockScreenSymbolName)
                    .font(.system(size: 15, weight: .semibold))
                    .widgetAccentable()

                Text("\(state.count)")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
            }
        }
    }
}

private struct LockScreenRectangularStreakView: View {
    let state: ColumnaWidgetState

    private var headline: String {
        if state.count == 0 {
            return "No streak yet"
        }
        return "\(state.count) day streak"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Image(systemName: state.flameState.lockScreenSymbolName)
                    .font(.headline.weight(.semibold))
                    .widgetAccentable()

                Text(headline)
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .lineLimit(1)
            }

            Text(state.flameState.lockScreenSubtitle)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Text(state.todayReadingTitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct LockScreenInlineStreakView: View {
    let state: ColumnaWidgetState

    private var labelText: String {
        switch state.flameState {
        case .lit:
            "\(state.count) day streak"
        case .waiting:
            "\(state.count)d · Not extended"
        case .grace:
            "\(state.count)d · Grace day"
        case .unlit:
            "Streak not extended"
        }
    }

    var body: some View {
        Label(labelText, systemImage: state.flameState.lockScreenSymbolName)
    }
}

// MARK: - Previews

#Preview("Home · Lit", as: .systemSmall) {
    ColumnaStreakWidget()
} timeline: {
    ColumnaStreakEntry(
        date: .now,
        state: ColumnaWidgetState(
            count: 14,
            flameState: .lit,
            todayReadingTitle: "I Believe in God the Father Almighty",
            courseTitle: "Catechism",
            dayNumber: 14
        )
    )
}

#Preview("Home · Waiting", as: .systemSmall) {
    ColumnaStreakWidget()
} timeline: {
    ColumnaStreakEntry(
        date: .now,
        state: ColumnaWidgetState(
            count: 14,
            flameState: .waiting,
            todayReadingTitle: "The Creation of Heaven and Earth",
            courseTitle: "Catechism",
            dayNumber: 15
        )
    )
}

#Preview("Home · Grace", as: .systemSmall) {
    ColumnaStreakWidget()
} timeline: {
    ColumnaStreakEntry(
        date: .now,
        state: ColumnaWidgetState(
            count: 14,
            flameState: .grace,
            todayReadingTitle: "Genesis 1–3",
            courseTitle: "Bible",
            dayNumber: 4
        )
    )
}

#Preview("Lock · Circular", as: .accessoryCircular) {
    ColumnaStreakWidget()
} timeline: {
    ColumnaStreakEntry(
        date: .now,
        state: ColumnaWidgetState(
            count: 14,
            flameState: .lit,
            todayReadingTitle: "I Believe in God",
            courseTitle: "Catechism",
            dayNumber: 14
        )
    )
    ColumnaStreakEntry(
        date: .now,
        state: ColumnaWidgetState(
            count: 14,
            flameState: .waiting,
            todayReadingTitle: "I Believe in God",
            courseTitle: "Catechism",
            dayNumber: 14
        )
    )
}

#Preview("Lock · Rectangular", as: .accessoryRectangular) {
    ColumnaStreakWidget()
} timeline: {
    ColumnaStreakEntry(
        date: .now,
        state: ColumnaWidgetState(
            count: 14,
            flameState: .waiting,
            todayReadingTitle: "I Believe in God the Father Almighty",
            courseTitle: "Catechism",
            dayNumber: 15
        )
    )
}
