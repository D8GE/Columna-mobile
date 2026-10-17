//
//  ReadingChoiceSheet.swift
//  Columna
//
//  Chooses which course the Journey follows. Swipe between the Catechism
//  and the Bible the same way Pillars moves between parts. The path stays
//  put until Done; a changed choice is committed then, under a short
//  loading cover.
//

import SwiftUI

enum ReadingText: String, CaseIterable, Identifiable {
    static let storageKey = "selectedReadingText"

    case catechism
    case bible

    var id: String { rawValue }

    var title: String {
        switch self {
        case .catechism: "Catechism"
        case .bible: "Bible"
        }
    }

    var detail: String {
        switch self {
        case .catechism: "Catechism of the Catholic Church"
        case .bible: "Sacred Scripture"
        }
    }

    var symbol: String {
        switch self {
        case .catechism: "text.book.closed"
        case .bible: "book.closed"
        }
    }
}

struct ReadingChoiceSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(ReadingText.storageKey) private var committedRaw = ReadingText.catechism.rawValue
    /// What the pager is showing. Stays local so the Journey does not switch
    /// until Done commits a different text.
    @State private var draftRaw: String

    /// Called only when Done confirms a different text than the one stored.
    var onCommit: (ReadingText) -> Void

    init(onCommit: @escaping (ReadingText) -> Void) {
        self.onCommit = onCommit
        let stored = UserDefaults.standard.string(forKey: ReadingText.storageKey)
            ?? ReadingText.catechism.rawValue
        _draftRaw = State(initialValue: stored)
    }

    private var draft: ReadingText {
        ReadingText(rawValue: draftRaw) ?? .catechism
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Text("Choose the text your Journey follows.")
                    .font(.subheadline)
                    .foregroundStyle(ColumnaPalette.inkMuted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                    .padding(.bottom, 8)

                TabView(selection: selectionBinding) {
                    ForEach(ReadingText.allCases) { text in
                        ReadingChoiceCard(text: text)
                            .tag(text)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .sensoryFeedback(.selection, trigger: draftRaw)
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment:
                        moveFocus(by: 1)
                    case .decrement:
                        moveFocus(by: -1)
                    @unknown default:
                        break
                    }
                }

                pageChrome
                    .padding(.horizontal, 28)
                    .padding(.top, 4)
                    .padding(.bottom, 16)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .navigationTitle("Reading")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { confirm() }
                }
            }
        }
        .tint(ColumnaPalette.bronze)
        .presentationDetents([.medium])
        .presentationBackground(ColumnaPalette.parchment)
    }

    private var selectionBinding: Binding<ReadingText> {
        Binding(
            get: { draft },
            set: { draftRaw = $0.rawValue }
        )
    }

    private var pageChrome: some View {
        HStack(spacing: 8) {
            ForEach(ReadingText.allCases) { text in
                Button {
                    withAnimation(.snappy(duration: 0.28)) {
                        draftRaw = text.rawValue
                    }
                } label: {
                    Capsule()
                        .fill(text == draft ? ColumnaPalette.bronze : ColumnaPalette.stone)
                        .frame(width: text == draft ? 22 : 8, height: 8)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(text.title)
                .accessibilityAddTraits(text == draft ? .isSelected : [])
            }
        }
        .animation(.snappy(duration: 0.28), value: draftRaw)
    }

    private func moveFocus(by offset: Int) {
        let texts = ReadingText.allCases
        guard let index = texts.firstIndex(of: draft) else { return }
        let next = index + offset
        guard texts.indices.contains(next) else { return }
        withAnimation(.snappy(duration: 0.28)) {
            draftRaw = texts[next].rawValue
        }
    }

    /// Swiping the sheet away leaves the stored text alone. Done is the
    /// only way a new choice reaches the Journey.
    private func confirm() {
        let chosen = draft
        if chosen.rawValue != committedRaw {
            onCommit(chosen)
        }
        dismiss()
    }
}

/// Covers the Journey while a newly chosen text takes over the path.
struct ReadingTransitionScreen: View {
    let text: ReadingText
    /// Fires once the bar has filled. The course swap waits for this so the
    /// path rebuild cannot stall the bar.
    var onFilled: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = false
    @State private var startedAt: Date?
    @State private var didReport = false

    var body: some View {
        ZStack {
            ColumnaPalette.parchment.ignoresSafeArea()

            VStack(spacing: 20) {
                Image(systemName: text.symbol)
                    .font(.system(size: 46, weight: .semibold))
                    .foregroundStyle(ColumnaPalette.bronze)
                    .scaleEffect(revealed ? 1 : 0.88)
                    .opacity(revealed ? 1 : 0)

                VStack(spacing: 6) {
                    Text(text.title)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(ColumnaPalette.ink)
                    Text(text.detail)
                        .font(.subheadline)
                        .foregroundStyle(ColumnaPalette.inkMuted)
                        .multilineTextAlignment(.center)
                }
                .opacity(revealed ? 1 : 0)

                ReadingTransitionBar(startedAt: startedAt, reduceMotion: reduceMotion)
                    .padding(.top, 4)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 32)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isModal)
        .accessibilityLabel("Opening the \(text.title)")
        .task {
            if reduceMotion {
                revealed = true
                // The sheet is still leaving. Wait it out, then hand off.
                try? await Task.sleep(for: .milliseconds(420))
                guard !Task.isCancelled else { return }
                reportFilled()
                return
            }
            // Start after the sheet's dismiss transaction so that animation
            // cannot stretch or restart the bar.
            await Task.yield()
            guard !Task.isCancelled else { return }
            startedAt = .now
            withAnimation(.spring(response: 0.46, dampingFraction: 0.74)) {
                revealed = true
            }
            try? await Task.sleep(for: .seconds(ReadingTransitionBar.barDuration))
            guard !Task.isCancelled else { return }
            reportFilled()
        }
    }

    private func reportFilled() {
        guard !didReport else { return }
        didReport = true
        onFilled()
    }
}

/// Fills on a clock instead of a layout animation. Animating the capsule's
/// width was restarted by the Journey's path update, so the bar lagged
/// behind the cover.
private struct ReadingTransitionBar: View {
    var startedAt: Date?
    var reduceMotion: Bool

    static let barDuration: TimeInterval = 1.12
    private static let trackWidth: CGFloat = 132
    /// A bronze nub so the empty track does not look broken on the first tick.
    private static let minimumProgress: Double = 8 / 132

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: reduceMotion || startedAt == nil)) { timeline in
            let progress = fill(at: timeline.date)
            Capsule()
                .fill(ColumnaPalette.stone.opacity(0.35))
                .frame(width: Self.trackWidth, height: 8)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(ColumnaPalette.bronze)
                        .frame(width: Self.trackWidth * progress, height: 8)
                }
                .transaction { transaction in
                    transaction.animation = nil
                }
        }
        // A view created paused does not always start scheduling when `paused` flips.
        .id(startedAt == nil)
    }

    private func fill(at date: Date) -> Double {
        guard !reduceMotion else { return 1 }
        guard let startedAt else { return Self.minimumProgress }
        let t = min(max(date.timeIntervalSince(startedAt) / Self.barDuration, 0), 1)
        // Ease-out, measured from the nub. Ease-in held the bar at its
        // minimum width for the first part of the cover, which read as lag.
        let eased = 1 - pow(1 - t, 3)
        return Self.minimumProgress + (1 - Self.minimumProgress) * eased
    }
}

private struct ReadingChoiceCard: View {
    let text: ReadingText

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: text.symbol)
                .font(.largeTitle.weight(.semibold))
                .foregroundStyle(ColumnaPalette.bronze)
            VStack(spacing: 6) {
                Text(text.title)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.ink)
                Text(text.detail)
                    .font(.subheadline)
                    .foregroundStyle(ColumnaPalette.inkMuted)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(text.title), \(text.detail)")
        .accessibilityHint("Swipe left or right to choose the reading.")
    }
}

#Preview {
    ReadingChoiceSheet { _ in }
}
