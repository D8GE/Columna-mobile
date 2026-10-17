//
//  BibleReaderView.swift
//  Columna
//
//  Scripture sitting. The page is demo text until the Bible is added.
//  Finishing it advances the Bible course only.
//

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

    private var canMarkComplete: Bool {
        !BibleCourse.isComplete(day: reading.dayNumber)
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text(BibleDemoPassage.reference)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ColumnaPalette.bronzeDeep)

                    ForEach(Array(BibleDemoPassage.paragraphs.enumerated()), id: \.offset) { _, paragraph in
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
            .background(ColumnaPalette.parchmentLight)
            .padding(.top, -Self.inwardRadius)
            .padding(.bottom, -Self.inwardRadius)
            .zIndex(-1)

            bottomBar
        }
        .background(ColumnaPalette.parchment.ignoresSafeArea())
        .fullScreenCover(item: $sittingFinish) { finish in
            PostReadingCover(
                finish: finish,
                readingTitle: reading.title,
                dayNumber: reading.dayNumber,
                sourceURL: BibleCourse.demoSource,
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
        Button(canMarkComplete ? "Mark complete" : "Done") {
            guard canMarkComplete else {
                dismiss()
                return
            }
            ColumnaSound.complete.play()
            let elapsed = Date.now.timeIntervalSince(readingStartedAt)
            let didExtendStreak = !ReadingStreak.snapshot().completedToday
            ReadingStreak.recordCompletion()
            let earnedXP = ReadingXP.awardCompletion()
            BibleCourse.recordDayCompletion(reading.dayNumber)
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
        .accessibilityHint(
            canMarkComplete
                ? "Shows a confirmation that this reading is finished."
                : "Closes this reading."
        )
        .background {
            ReaderChromeInwardEdge(radius: Self.inwardRadius, edge: .top)
                .fill(ColumnaPalette.parchment)
                .ignoresSafeArea(edges: .bottom)
        }
        .contentShape(ReaderChromeInwardEdge(radius: Self.inwardRadius, edge: .top))
    }
}

enum BibleDemoPassage {
    static let reference = "Sample reading"

    static let paragraphs = [
        "This sitting is a stand-in for Scripture. The Bible course uses this page until the text itself is added.",
        "Read it the way you would a short passage: slowly, and all the way through. When you are finished, mark the sitting complete. That moves this course forward and leaves the Catechism where it was.",
        "A voice says, Cry. And he said, What shall I cry? All flesh is grass, and all the goodliness thereof is as the flower of the field.",
        "The grass withereth, the flower fadeth: because the spirit of the Lord bloweth upon it: surely the people is grass.",
        "The grass withereth, the flower fadeth: but the word of our God shall stand for ever.",
        "The lines above are a familiar public-domain passage, here only so the page has something real to read. Later sittings will open the Bible itself."
    ]
}

#Preview {
    BibleReaderView(reading: BibleReading(dayNumber: 1, title: "In the beginning"))
        .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
