//
//  OnboardingView.swift
//  Columna
//

import SwiftUI

struct OnboardingView: View {
    @Binding var hasSeenOnboarding: Bool
    @State private var page = 0

    private let pages: [(title: String, body: String, symbol: String)] = [
        (
            "A daily path through the Catechism.",
            "Columna is a quiet habit: one short sitting, in order, from the Prologue forward.",
            "building.columns.fill"
        ),
        (
            "About five minutes.",
            "Each day is a handful of paragraphs — a short article, not a lecture. Tomorrow’s node appears when the date changes.",
            "hourglass"
        ),
        (
            "We open the official text.",
            "Readings live on the Holy See’s site. Columna never hosts the Catechism; we only keep the path and open the right page.",
            "safari"
        )
    ]

    var body: some View {
        ZStack {
            ColumnaPalette.journeyNight.ignoresSafeArea()
            Circle()
                .fill(ColumnaPalette.bronze.opacity(0.12))
                .frame(width: 280, height: 280)
                .offset(x: 120, y: -220)
                .blur(radius: 8)
            Circle()
                .fill(ColumnaPalette.column.opacity(0.18))
                .frame(width: 220, height: 220)
                .offset(x: -140, y: 280)
                .blur(radius: 6)

            VStack(spacing: 0) {
                Spacer(minLength: 24)

                Text("COLUMNA")
                    .font(.caption.weight(.semibold))
                    .tracking(3)
                    .foregroundStyle(ColumnaPalette.bronze)

                TabView(selection: $page) {
                    ForEach(pages.indices, id: \.self) { index in
                        VStack(spacing: 22) {
                            Image(systemName: pages[index].symbol)
                                .font(.system(size: 42, weight: .medium))
                                .foregroundStyle(ColumnaPalette.journeyHeader)
                                .padding(.top, 12)

                            Text(pages[index].title)
                                .font(.largeTitle.weight(.semibold))
                                .foregroundStyle(ColumnaPalette.parchment)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 8)

                            Text(pages[index].body)
                                .font(.body)
                                .foregroundStyle(ColumnaPalette.parchment.opacity(0.72))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 12)
                        }
                        .padding(.horizontal, 28)
                        .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                HStack(spacing: 8) {
                    ForEach(pages.indices, id: \.self) { index in
                        Capsule()
                            .fill(index == page ? ColumnaPalette.bronze : ColumnaPalette.parchment.opacity(0.22))
                            .frame(width: index == page ? 22 : 7, height: 7)
                    }
                }
                .padding(.bottom, 28)

                Button(action: advance) {
                    Text(page == pages.count - 1 ? "Begin the journey" : "Continue")
                        .font(.headline)
                        .foregroundStyle(ColumnaPalette.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(ColumnaPalette.journeyHeader, in: Capsule())
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 36)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func advance() {
        if page < pages.count - 1 {
            withAnimation(.easeInOut(duration: 0.28)) { page += 1 }
        } else {
            JourneyProgress.markJourneyStartedIfNeeded()
            hasSeenOnboarding = true
        }
    }
}

#Preview {
    OnboardingView(hasSeenOnboarding: .constant(false))
}
