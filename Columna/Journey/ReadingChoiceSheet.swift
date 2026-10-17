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

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = false
    @State private var progress: Double = 0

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

                Capsule()
                    .fill(ColumnaPalette.stone.opacity(0.35))
                    .frame(width: 132, height: 8)
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(ColumnaPalette.bronze)
                            .frame(width: max(8, 132 * progress), height: 8)
                    }
                    .padding(.top, 4)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 32)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isModal)
        .accessibilityLabel("Opening the \(text.title)")
        .onAppear {
            if reduceMotion {
                revealed = true
                progress = 1
                return
            }
            withAnimation(.spring(response: 0.46, dampingFraction: 0.74)) {
                revealed = true
            }
            withAnimation(.easeInOut(duration: 1.12)) {
                progress = 1
            }
        }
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
