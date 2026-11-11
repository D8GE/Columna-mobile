import SwiftData
import SwiftUI

struct BibleReading: Identifiable, Hashable {
    let dayNumber: Int
    let title: String

    var id: Int { dayNumber }
}

struct BibleReaderView: View {
    let reading: BibleReading

    @Environment(\.dismiss) private var dismiss
    @Namespace private var completeTransition
    @Query private var preferences: [ReaderPreferences]
    @State private var sittingFinish: SittingFinish?
    @State private var showingEarlyExitWarning = false
    @State private var confirmsExit = false
    @State private var readingStartedAt = Date.now

    private var readingSize: Double {
        ReaderZoom.clamp(preferences.first?.readingSize ?? ReaderZoom.defaultValue)
    }

    private var passagePointSize: CGFloat {
        ReaderZoom.pointSize(for: readingSize)
    }

    private static let inwardRadius: CGFloat = 24

    var body: some View {
        let passage = BibleText.passage(forDay: reading.dayNumber)
        VStack(spacing: 0) {
            topBar

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text(passage.reference)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ColumnaPalette.bronzeDeep)

                    ForEach(Array(passage.paragraphs.enumerated()), id: \.offset) { _, paragraph in
                        Text(paragraph)
                            .font(.system(size: passagePointSize, weight: .regular, design: .serif))
                            .foregroundStyle(ColumnaPalette.inkLight)
                            .lineSpacing(8 * passagePointSize / 21)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 28)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.hidden)
            .background { BibleReaderPageBackground() }
            .padding(.top, -Self.inwardRadius)
            .padding(.bottom, -Self.inwardRadius)
            .zIndex(-1)

            bottomBar
        }
        .background(ColumnaPalette.parchment.ignoresSafeArea())
        .fullScreenCover(item: $sittingFinish) { finish in
            PostReadingCover(
                finish: finish,
                readingText: .bible,
                readingTitle: reading.title,
                dayNumber: reading.dayNumber,
                sourceURL: BibleCourse.sourceURL(forDay: reading.dayNumber),
                completeTransition: completeTransition,
                onDismissReader: { dismiss() }
            )
            .presentationBackground(ColumnaPalette.parchment)
            .interactiveDismissDisabled()
        }
        .fullScreenCover(isPresented: $showingEarlyExitWarning) {
            ReadingExitWarningView(
                readingTitle: reading.title,
                dayNumber: reading.dayNumber,
                onContinue: { showingEarlyExitWarning = false },
                onExit: { dismiss() }
            )
            .presentationBackground(ColumnaPalette.parchment)
            .interactiveDismissDisabled()
        }
        .interactiveDismissDisabled(confirmsExit)
        .task {
            try? await Task.sleep(for: .seconds(ReadingExitWarningView.minimumOpenInterval))
            confirmsExit = true
        }
    }

    private func closeReading() {
        if Date.now.timeIntervalSince(readingStartedAt) >= ReadingExitWarningView.minimumOpenInterval {
            showingEarlyExitWarning = true
        } else {
            dismiss()
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Button("Close") { closeReading() }
                .font(.body.weight(.semibold))
                .foregroundStyle(ColumnaPalette.bronzeDeep)

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 2) {
                Text("Day \(reading.dayNumber)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.ink)
                Text(reading.title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(ColumnaPalette.inkMuted)
                    .lineLimit(1)
            }
            .accessibilityElement(children: .combine)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 10)
        .padding(.bottom, Self.inwardRadius)
        .background {
            ReaderChromeInwardEdge(radius: Self.inwardRadius, edge: .bottom)
                .fill(ColumnaPalette.parchment)
                .ignoresSafeArea(edges: .top)
        }
        .contentShape(ReaderChromeInwardEdge(radius: Self.inwardRadius, edge: .bottom))
    }

    private var bottomBar: some View {
        Button("Mark complete") {
            ColumnaSound.complete.play()
            let elapsed = Date.now.timeIntervalSince(readingStartedAt)
            let didExtendStreak = !ReadingStreak.snapshot().completedToday
            ReadingStreak.recordCompletion()
            let earnedXP = ReadingXP.awardCompletion()
            BibleCourse.recordDayCompletion(reading.dayNumber)
            if let sitting = BibleCatalog.day(reading.dayNumber),
               let book = BibleText.book(id: sitting.page) {
                let hadPrior = BibleCatalog.days.contains { $0.page == book.id && $0.day < sitting.day }
                ReadingPace.record(
                    sittingID: ReadingPace.bibleSittingID(sitting.day),
                    containerID: ReadingPace.bibleContainerID(book.id),
                    duration: elapsed,
                    isFirstInContainer: !hadPrior
                )
            }
            var streakCount = 0
            var streakDays: [Date] = []
            if didExtendStreak {
                let snapshot = ReadingStreak.snapshot()
                streakCount = snapshot.count
                streakDays = snapshot.completedDays
            }
            sittingFinish = SittingFinish(
                earnedXP: earnedXP,
                elapsedTime: elapsed,
                sectionBonusXP: 0,
                sectionCompletion: nil,
                didExtendStreak: didExtendStreak,
                streakCount: streakCount,
                streakDays: streakDays
            )
        }
        .buttonStyle(ColumnaPrimaryButtonStyle())
        .zoomTransitionSource(id: "sittingComplete", in: completeTransition)
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .padding(.top, Self.inwardRadius)
        .accessibilityHint("Shows a confirmation that this reading is finished.")
        .background {
            ReaderChromeInwardEdge(radius: Self.inwardRadius, edge: .top)
                .fill(ColumnaPalette.parchment)
                .ignoresSafeArea(edges: .bottom)
        }
        .contentShape(ReaderChromeInwardEdge(radius: Self.inwardRadius, edge: .top))
    }
}

/// Reading-page fill. The page itself stays on the light parchment. On iPhone Duo,
/// `toolbarVerticalEdge` names the safe-area edge the vertical bar occupies.
/// Apple's iPhone Duo guidance is to keep foreground content inside that safe
/// area and extend the surrounding background behind the bar with
/// `ignoresSafeArea`, so the column uses the same chrome color as the rest of the app.
private struct BibleReaderPageBackground: View {
    var body: some View {
        if #available(iOS 27.1, *) {
            BibleReaderDuoPageBackground()
        } else {
            ColumnaPalette.parchmentLight
        }
    }
}

@available(iOS 27.1, *)
private struct BibleReaderDuoPageBackground: View {
    @Environment(\.toolbarVerticalEdge) private var toolbarVerticalEdge

    var body: some View {
        if let edge = BibleReaderVerticalEdge(toolbarEdge: toolbarVerticalEdge) {
            BibleReaderBarPagedBackground(edge: edge)
        } else {
            ColumnaPalette.parchmentLight
        }
    }
}

@available(iOS 27.1, *)
private struct BibleReaderBarPagedBackground: View {
    var edge: BibleReaderVerticalEdge

    var body: some View {
        GeometryReader { proxy in
            let margins = BibleReaderBarMargins.resolving(
                edge: edge,
                safeLeading: proxy.safeAreaInsets.leading,
                safeTrailing: proxy.safeAreaInsets.trailing
            )
            ZStack {
                ColumnaPalette.parchment
                ColumnaPalette.parchmentLight
                    .padding(.leading, margins.leading)
                    .padding(.trailing, margins.trailing)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .ignoresSafeArea(.container, edges: .horizontal)
    }
}

enum BibleReaderVerticalEdge: Equatable {
    case leading
    case trailing
}

extension BibleReaderVerticalEdge {
    @available(iOS 27.1, *)
    init?(toolbarEdge: HorizontalEdge?) {
        if toolbarEdge == .leading {
            self = .leading
        } else if toolbarEdge == .trailing {
            self = .trailing
        } else {
            return nil
        }
    }
}

/// How far the light reading page stays clear of a vertical bar.
struct BibleReaderBarMargins: Equatable {
    var leading: CGFloat
    var trailing: CGFloat

    static let none = BibleReaderBarMargins(leading: 0, trailing: 0)

    static func resolving(
        edge: BibleReaderVerticalEdge?,
        safeLeading: CGFloat,
        safeTrailing: CGFloat
    ) -> BibleReaderBarMargins {
        switch edge {
        case .leading:
            return BibleReaderBarMargins(leading: max(safeLeading, 0), trailing: 0)
        case .trailing:
            return BibleReaderBarMargins(leading: 0, trailing: max(safeTrailing, 0))
        case nil:
            return .none
        }
    }
}

#Preview {
    BibleReaderView(reading: BibleReading(dayNumber: 1, title: "In the beginning"))
        .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
