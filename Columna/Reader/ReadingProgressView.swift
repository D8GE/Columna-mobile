import SwiftData
import SwiftUI

struct ReadingJourneyProgress: Equatable {
    struct CourseProgress: Equatable {
        let title: String
        let completed: Int
        let total: Int

        var percent: Int {
            ReadingJourneyProgress.percent(completed: completed, total: total)
        }

        var fraction: Double {
            guard total > 0 else { return 0 }
            return min(1, Double(completed) / Double(total))
        }

        var countPhrase: String {
            "\(completed) of \(total) \(total == 1 ? "sitting" : "sittings") finished"
        }

        var shortTitle: String {
            title.hasPrefix("the ") ? String(title.dropFirst(4)) : title
        }
    }

    let containerKind: String
    let containerTitle: String
    let positionLabel: String?
    let percent: Int
    let completed: Int
    let total: Int
    let unit: String
    let nextLabel: String?
    let nextTitle: String?
    let course: CourseProgress
    let pace: ReadingPaceSnapshot

    var isComplete: Bool {
        total > 0 && completed >= total
    }

    var remaining: Int {
        max(0, total - completed)
    }

    var countPhrase: String {
        "\(completed) of \(total) \(total == 1 ? unit : "\(unit)s")"
    }

    var remainingPhrase: String {
        if isComplete {
            return "Every \(unit) in \(containerTitle) is finished."
        }
        let noun = remaining == 1 ? unit : "\(unit)s"
        return "\(remaining) \(noun) left in this \(containerKind)."
    }

    var accessibilitySummary: String {
        var parts = [containerTitle, "\(percent) percent", remainingPhrase]
        parts.append("\(course.percent) percent of \(course.title), \(course.countPhrase)")
        if let nextTitle, !nextTitle.isEmpty {
            if let nextLabel, !nextLabel.isEmpty {
                parts.append("Up next, \(nextLabel), \(nextTitle)")
            } else {
                parts.append("Up next, \(nextTitle)")
            }
        }
        return parts.joined(separator: ". ")
    }

    static func current(text: ReadingText, dayNumber: Int?) -> ReadingJourneyProgress? {
        guard let dayNumber else { return nil }
        switch text {
        case .catechism:
            return catechismProgress(dayNumber: dayNumber)
        case .bible:
            return bibleProgress(dayNumber: dayNumber)
        }
    }

    fileprivate static func percent(completed: Int, total: Int) -> Int {
        guard total > 0 else { return 0 }
        if completed >= total { return 100 }
        if completed <= 0 { return 0 }
        return min(99, max(1, Int((Double(completed) / Double(total) * 100).rounded())))
    }

    private static func catechismProgress(dayNumber: Int) -> ReadingJourneyProgress? {
        guard let sitting = CatechismCatalog.day(dayNumber) else { return nil }
        let path = CatechismCatalog.days
        guard let part = CatechismCatalog.part(containingDay: sitting.day) else { return nil }
        let partSittings = path.filter { part.contains(day: $0.day) }
        guard !partSittings.isEmpty else { return nil }
        let done = JourneyProgress.completedCanonicalDays()
        let completedSittings = partSittings.filter { done.contains($0.canonicalDay) }
        let upcoming = partSittings.first { $0.day > sitting.day && !done.contains($0.canonicalDay) }
        let parts = CatechismCatalog.partsOutline
        let position = parts.firstIndex { $0.name == part.name }.map { "Part \($0 + 1) of \(parts.count)" }
        return ReadingJourneyProgress(
            containerKind: "part",
            containerTitle: part.name,
            positionLabel: position,
            percent: percent(completed: completedSittings.count, total: partSittings.count),
            completed: completedSittings.count,
            total: partSittings.count,
            unit: "sitting",
            nextLabel: upcoming.map { "Day \($0.day)" },
            nextTitle: upcoming?.title,
            course: CourseProgress(
                title: "the Catechism",
                completed: path.filter { done.contains($0.canonicalDay) }.count,
                total: path.count
            ),
            pace: ReadingPace.snapshot(
                sittingIDs: completedSittings.map { ReadingPace.catechismSittingID($0.canonicalDay) },
                containerID: ReadingPace.catechismContainerID(part.name),
                remainingSittings: partSittings.count - completedSittings.count,
                containerKind: "part"
            )
        )
    }

    private static func bibleProgress(dayNumber: Int) -> ReadingJourneyProgress? {
        guard let sitting = BibleCatalog.day(dayNumber),
              let book = BibleText.book(id: sitting.page) else {
            return nil
        }
        let path = BibleCatalog.days
        let bookDays = path.filter { $0.page == book.id }
        guard !bookDays.isEmpty, book.chapterCount > 0 else { return nil }
        let finishedThrough = BibleCourse.completedDay()
        let completedSittings = bookDays.filter { $0.day <= finishedThrough }
        let chaptersRead = min(
            book.chapterCount,
            completedSittings.reduce(0) { $0 + ($1.to - $1.from + 1) }
        )
        let upcoming = bookDays.first { $0.day > sitting.day && $0.day > finishedThrough }
        var bookOrder: [String] = []
        for day in path where !bookOrder.contains(day.page) {
            bookOrder.append(day.page)
        }
        let position = bookOrder.firstIndex(of: book.id).map { "Book \($0 + 1) of \(bookOrder.count)" }
        return ReadingJourneyProgress(
            containerKind: "book",
            containerTitle: book.drName,
            positionLabel: position,
            percent: percent(completed: chaptersRead, total: book.chapterCount),
            completed: chaptersRead,
            total: book.chapterCount,
            unit: "chapter",
            nextLabel: upcoming.map { "Day \($0.day)" },
            nextTitle: upcoming?.title,
            course: CourseProgress(
                title: "the Bible",
                completed: min(finishedThrough, path.count),
                total: path.count
            ),
            pace: ReadingPace.snapshot(
                sittingIDs: completedSittings.map { ReadingPace.bibleSittingID($0.day) },
                containerID: ReadingPace.bibleContainerID(book.id),
                remainingSittings: bookDays.count - completedSittings.count,
                containerKind: "book"
            )
        )
    }
}

struct ReadingProgressView: View {
    let progress: ReadingJourneyProgress
    let readingTitle: String?
    let dayNumber: Int?
    let sourceURL: URL
    let onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false
    @State private var draw: Double = 0
    @State private var insight: ReadingInsight?

    init(
        progress: ReadingJourneyProgress,
        readingTitle: String?,
        dayNumber: Int?,
        sourceURL: URL,
        onContinue: @escaping () -> Void
    ) {
        self.progress = progress
        self.readingTitle = readingTitle
        self.dayNumber = dayNumber
        self.sourceURL = sourceURL
        self.onContinue = onContinue
        _insight = State(initialValue: ReadingInsight.choose(for: progress.pace))
    }

    private var accent: Color {
        progress.isComplete ? ColumnaPalette.completed : ColumnaPalette.bronzeDeep
    }

    private var reveal: Double {
        reduceMotion ? 1 : draw
    }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                ScrollView {
                    progressContent
                        .frame(maxWidth: .infinity, minHeight: geo.size.height)
                }
                .scrollIndicators(.hidden)
            }

            ReadingFinishToolbar(
                suggestedTitle: ReadingReflectionCopy.suggestedTitle(
                    readingTitle: readingTitle,
                    dayNumber: dayNumber
                ),
                dayNumber: dayNumber,
                sourceURL: sourceURL,
                continueHint: "Continues from this progress.",
                onContinue: onContinue
            )
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ColumnaPalette.parchment.ignoresSafeArea())
        .onAppear {
            if reduceMotion {
                appeared = true
                draw = 1
            } else {
                withAnimation(.spring(response: 0.58, dampingFraction: 0.74)) {
                    appeared = true
                }
                withAnimation(.spring(response: 1.1, dampingFraction: 0.88).delay(0.12)) {
                    draw = 1
                }
            }
        }
        .sensoryFeedback(
            progress.isComplete ? .success : .impact(weight: .light, intensity: 0.7),
            trigger: appeared
        )
        .accessibilityAddTraits(.isModal)
    }

    private var progressContent: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 8)

            header
                .padding(.horizontal, 28)
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 18)

            hero
                .padding(.top, 24)
                .padding(.horizontal, 28)
                .opacity(appeared ? 1 : 0)
                .scaleEffect(appeared || reduceMotion ? 1 : 0.9)

            detailsCard
                .padding(.top, 28)
                .padding(.horizontal, 24)
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 14)

            Spacer(minLength: 20)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        [progress.accessibilitySummary, insight?.accessibilityLabel]
            .compactMap { $0 }
            .joined(separator: ". ")
    }

    private var header: some View {
        VStack(spacing: 6) {
            if let position = progress.positionLabel {
                Text(position.uppercased())
                    .font(.caption.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(ColumnaPalette.bronzeDeep)
            }
            Text(progress.containerTitle)
                .font(.system(.largeTitle, design: .rounded).weight(.heavy))
                .foregroundStyle(ColumnaPalette.ink)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var hero: some View {
        VStack(spacing: 18) {
            ZStack {
                ProgressRing(fraction: progress.fraction * reveal, tint: accent)
                    .frame(width: 184, height: 184)

                VStack(spacing: 2) {
                    if progress.isComplete {
                        Image(systemName: "checkmark")
                            .font(.system(size: 44, weight: .heavy))
                            .foregroundStyle(ColumnaPalette.completed)
                            .symbolEffect(.bounce, value: appeared)
                    } else {
                        Text("\(progress.percent)%")
                            .font(.system(size: 48, weight: .heavy, design: .rounded))
                            .foregroundStyle(ColumnaPalette.ink)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                    }
                    Text(progress.countPhrase)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ColumnaPalette.inkMuted)
                        .monospacedDigit()
                }
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 30)
            }

            Text(progress.remainingPhrase)
                .font(.headline.weight(.semibold))
                .foregroundStyle(progress.isComplete || (progress.remaining > 0 && progress.remaining <= 3)
                    ? accent
                    : ColumnaPalette.inkMuted)
                .multilineTextAlignment(.center)
        }
        .accessibilityHidden(true)
    }

    private var detailsCard: some View {
        VStack(spacing: 0) {
            if let insight {
                StatRow(symbol: insight.symbol, eyebrow: insight.eyebrow) {
                    Text(insight.value)
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .foregroundStyle(ColumnaPalette.ink)
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)
                }
                rowDivider
            }

            StatRow(symbol: "books.vertical.fill", eyebrow: progress.course.shortTitle) {
                Text("\(progress.course.percent)%")
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .foregroundStyle(ColumnaPalette.ink)
                    .monospacedDigit()
                JourneyProgressTrack(
                    fraction: progress.course.fraction * reveal,
                    tint: ColumnaPalette.completed,
                    height: 8
                )
                .padding(.top, 6)
            }

            if let nextTitle = progress.nextTitle, !nextTitle.isEmpty {
                rowDivider
                StatRow(
                    symbol: "arrow.right",
                    eyebrow: progress.nextLabel ?? "Up next"
                ) {
                    Text(nextTitle)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(ColumnaPalette.bronzeDeep)
                        .lineLimit(2)
                }
            }
        }
        .background(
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
        .accessibilityHidden(true)
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(ColumnaPalette.stone.opacity(0.6))
            .frame(height: 1)
            .padding(.leading, 70)
    }
}

private extension ReadingJourneyProgress {
    var fraction: Double {
        guard total > 0 else { return 0 }
        return min(1, Double(completed) / Double(total))
    }
}

private struct StatRow<Content: View>: View {
    let symbol: String
    let eyebrow: String
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            Image(systemName: symbol)
                .font(.body.weight(.bold))
                .foregroundStyle(ColumnaPalette.bronzeDeep)
                .frame(width: 40, height: 40)
                .background(ColumnaPalette.bronze.opacity(0.18), in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(eyebrow.uppercased())
                    .font(.caption.weight(.bold))
                    .tracking(1.0)
                    .foregroundStyle(ColumnaPalette.bronzeDeep)
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}

private struct ProgressRing: View {
    let fraction: Double
    let tint: Color
    var lineWidth: CGFloat = 18

    var body: some View {
        ZStack {
            Circle()
                .stroke(ColumnaPalette.stone.opacity(0.45), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(fraction, 0), 1))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(lineWidth / 2)
    }
}

private struct JourneyProgressTrack: View {
    let fraction: Double
    let tint: Color
    var height: CGFloat = 14

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width * min(max(fraction, 0), 1)
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(ColumnaPalette.stone.opacity(0.45))
                Capsule(style: .continuous)
                    .fill(tint)
                    .frame(width: max(fraction > 0 ? height : 0, width))
            }
        }
        .frame(height: height)
    }
}

#Preview("Catechism") {
    ReadingProgressView(
        progress: ReadingJourneyProgress(
            containerKind: "part",
            containerTitle: "Profession of Faith",
            positionLabel: "Part 1 of 4",
            percent: 7,
            completed: 12,
            total: 172,
            unit: "sitting",
            nextLabel: "Day 13",
            nextTitle: "Paragraph 2. The Father",
            course: .init(title: "the Catechism", completed: 12, total: 365),
            pace: ReadingPaceSnapshot(
                durations: Array(repeating: 360, count: 12),
                completedSittings: 12,
                remainingSittings: 160,
                startedAt: Calendar.current.date(byAdding: .day, value: -11, to: .now),
                containerKind: "part"
            )
        ),
        readingTitle: "Paragraph 2. The Father",
        dayNumber: 12,
        sourceURL: CatechismSource.defaultPage,
        onContinue: {}
    )
    .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}

#Preview("Bible") {
    ReadingProgressView(
        progress: ReadingJourneyProgress(
            containerKind: "book",
            containerTitle: "Genesis",
            positionLabel: "Book 1 of 73",
            percent: 32,
            completed: 16,
            total: 50,
            unit: "chapter",
            nextLabel: "Day 5",
            nextTitle: "Genesis 17–20",
            course: .init(title: "the Bible", completed: 4, total: 365),
            pace: ReadingPaceSnapshot(
                durations: Array(repeating: 480, count: 4),
                completedSittings: 4,
                remainingSittings: 8,
                startedAt: Calendar.current.date(byAdding: .day, value: -3, to: .now),
                containerKind: "book"
            )
        ),
        readingTitle: "Genesis 13–16",
        dayNumber: 4,
        sourceURL: BibleCourse.demoSource,
        onContinue: {}
    )
    .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
