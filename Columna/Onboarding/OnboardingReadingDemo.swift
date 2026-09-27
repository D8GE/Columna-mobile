//
//  OnboardingReadingDemo.swift
//  Columna
//
//  The Day 1 Prologue sitting, live from vatican.va, inside onboarding. The
//  reader sees the real thing before deciding anything. Skip and Complete
//  both move on; only Complete lights the flame.
//

import SwiftData
import SwiftUI

struct OnboardingReadingDemo: View {
    let onFinish: (ReadingOutcome) -> Void

    @State private var pageLoad: CatechismPageLoad = .loading

    private let day = CatechismCatalog.day(1)
    private var url: URL { CatechismSource.url(forDay: 1) }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 14)

            readerCard
                .padding(.horizontal, 16)

            HStack(spacing: 12) {
                Button("Skip") {
                    ColumnaSound.tap.play()
                    onFinish(.skipped)
                }
                    .buttonStyle(ColumnaSecondaryButtonStyle.onboarding)
                    .frame(maxWidth: 140)
                    .accessibilityHint("Moves on without finishing today's reading.")

                Button("Complete") {
                    guard pageLoad == .ready else { return }
                    ColumnaSound.complete.play()
                    ReadingStreak.recordCompletion()
                    ReadingXP.awardCompletion()
                    JourneyProgress.recordDayCompletion(1)
                    onFinish(.completed)
                }
                .buttonStyle(ColumnaPrimaryButtonStyle(pressHaptic: .success))
                .disabled(pageLoad != .ready)
                .accessibilityHint("Marks Day 1 read and lights your streak.")
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 24)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("DAY 1 · \((day?.part ?? "Prologue").uppercased())")
                    .font(.caption.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(ColumnaPalette.onBronze)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(ColumnaPalette.bronzeDeep, in: Capsule())

                Text(day?.sectionRangeLabel ?? "")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.inkMuted)

                Spacer(minLength: 0)

                HStack(spacing: 4) {
                    Circle()
                        .fill(ColumnaPalette.completed)
                        .frame(width: 6, height: 6)
                    Text("Live · vatican.va")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(ColumnaPalette.inkMuted)
                }
            }

            Text("Try today's sitting.")
                .font(.title2.weight(.semibold))
                .foregroundStyle(ColumnaPalette.ink)

            Text(day?.title ?? "The life of man — to know and love God")
                .font(.subheadline)
                .foregroundStyle(ColumnaPalette.inkMuted)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var readerCard: some View {
        ZStack {
            CatechismWebView(url: url, pageLoad: $pageLoad)

            if pageLoad == .loading {
                VStack(spacing: 10) {
                    ProgressView()
                        .tint(ColumnaPalette.bronzeDeep)
                        .controlSize(.large)
                    Text("Opening the Holy See's page…")
                        .font(.footnote)
                        .foregroundStyle(ColumnaPalette.inkMuted)
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: pageLoad)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ColumnaPalette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(ColumnaPalette.stone.opacity(0.7), lineWidth: 1.5)
        )
        .shadow(color: ColumnaPalette.ink.opacity(0.08), radius: 16, y: 6)
        .accessibilityLabel("Catechism reading, Day 1, live from vatican.va")
    }
}

#Preview {
    OnboardingReadingDemo { _ in }
        .background(ColumnaPalette.parchment)
        .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
