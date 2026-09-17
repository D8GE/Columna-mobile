//
//  ReadingCompleteView.swift
//  Columna
//
//  Full-screen sitting complete: bounce, congratulations, then Continue
//  or add a reflection that lands in the Reflections tab.
//

import SwiftData
import SwiftUI

struct ReadingCompleteView: View {
    let readingTitle: String?
    let dayNumber: Int?
    let sourceURL: URL
    let onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false
    @State private var showingComposer = false
    @State private var didSaveReflection = false

    private var suggestedTitle: String {
        if let dayNumber, let readingTitle, !readingTitle.isEmpty {
            return "Day \(dayNumber) · \(readingTitle)"
        }
        if let readingTitle, !readingTitle.isEmpty {
            return readingTitle
        }
        if let dayNumber {
            return "Day \(dayNumber)"
        }
        return "Today’s sitting"
    }

    var body: some View {
        celebrationContent
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .animation(.snappy, value: didSaveReflection)
            .onAppear {
                if reduceMotion {
                    appeared = true
                } else {
                    withAnimation(.spring(response: 0.58, dampingFraction: 0.74)) {
                        appeared = true
                    }
                }
            }
            .sensoryFeedback(.success, trigger: appeared)
            .sheet(isPresented: $showingComposer) {
                AddReflectionSheet(
                    suggestedTitle: suggestedTitle,
                    dayNumber: dayNumber,
                    sourceURLString: sourceURL.absoluteString,
                    onSave: {
                        withAnimation(.snappy) {
                            didSaveReflection = true
                        }
                    }
                )
            }
            .accessibilityAddTraits(.isModal)
    }

    private var celebrationContent: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 8)

            ZStack {
                CelebrationBurst(isActive: appeared && !reduceMotion)
                    .frame(height: 220)
                    .allowsHitTesting(false)

                heroBadge
            }
            .frame(height: 220)

            VStack(spacing: 10) {
                Text("Congratulations!")
                    .font(.system(.largeTitle, design: .rounded).weight(.heavy))
                    .foregroundStyle(ColumnaPalette.ink)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)

                Text("You finished this sitting.")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.inkMuted)
                    .multilineTextAlignment(.center)

                if let readingTitle, !readingTitle.isEmpty {
                    Text(dayNumber.map { "Day \($0)  ·  \(readingTitle)" } ?? readingTitle)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(ColumnaPalette.bronzeDeep)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(ColumnaPalette.bronze.opacity(0.16), in: Capsule(style: .continuous))
                        .padding(.top, 6)
                }
            }
            .padding(.horizontal, 28)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 18)

            HStack(spacing: 10) {
                CompleteStatChip(symbol: "checkmark.seal.fill", label: "Sitting", value: "Done")
                CompleteStatChip(symbol: "book.closed.fill", label: "Catechism", value: "Read")
            }
            .padding(.top, 28)
            .padding(.horizontal, 24)
            .opacity(appeared ? 1 : 0)

            Spacer(minLength: 20)

            if didSaveReflection {
                Label("Saved to Reflections", systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.completed)
                    .padding(.bottom, 8)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            VStack(spacing: 12) {
                Button("Continue") {
                    onContinue()
                }
                .buttonStyle(ColumnaPrimaryButtonStyle())
                .accessibilityHint("Closes this sitting.")

                Button(didSaveReflection ? "Add another reflection" : "Add a reflection") {
                    showingComposer = true
                }
                .buttonStyle(ColumnaSecondaryButtonStyle())
                .accessibilityHint("Writes a note that is saved in Reflections.")
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 28)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 24)
        }
    }

    private var heroBadge: some View {
        ZStack {
            Circle()
                .fill(ColumnaPalette.completed.opacity(0.18))
                .frame(width: 168, height: 168)
                .scaleEffect(appeared ? 1 : 0.55)

            Circle()
                .fill(ColumnaPalette.completed)
                .frame(width: 118, height: 118)
                .shadow(color: ColumnaPalette.completed.opacity(0.35), radius: 16, y: 8)
                .scaleEffect(appeared ? 1 : 0.2)

            Image(systemName: "star.fill")
                .font(.system(size: 54, weight: .bold))
                .foregroundStyle(ColumnaPalette.onBronze)
                .symbolEffect(.bounce, value: appeared)
                .scaleEffect(appeared ? 1 : 0.2)
        }
        .accessibilityHidden(true)
    }
}

private struct CompleteStatChip: View {
    let symbol: String
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.title2.weight(.semibold))
                .foregroundStyle(ColumnaPalette.bronzeDeep)
            Text(value)
                .font(.headline.weight(.bold))
                .foregroundStyle(ColumnaPalette.ink)
            Text(label.uppercased())
                .font(.caption2.weight(.bold))
                .tracking(0.8)
                .foregroundStyle(ColumnaPalette.inkMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(ColumnaPalette.surface)
                .shadow(color: ColumnaPalette.ink.opacity(0.07), radius: 8, y: 3)
        )
    }
}

private struct CelebrationBurst: View {
    let isActive: Bool

    private let sparks: [(angle: Double, distance: CGFloat, symbol: String, color: Color, size: CGFloat)] = [
        (0, 92, "sparkle", ColumnaPalette.bronze, 14),
        (36, 86, "star.fill", ColumnaPalette.journeyHeader, 10),
        (72, 98, "circle.fill", ColumnaPalette.completed, 7),
        (108, 80, "sparkle", ColumnaPalette.bronzeDeep, 12),
        (144, 94, "star.fill", ColumnaPalette.completed, 9),
        (180, 88, "circle.fill", ColumnaPalette.bronze, 6),
        (216, 96, "sparkle", ColumnaPalette.journeyHeader, 13),
        (252, 82, "star.fill", ColumnaPalette.bronzeDeep, 8),
        (288, 90, "circle.fill", ColumnaPalette.completed, 7),
        (324, 100, "sparkle", ColumnaPalette.bronze, 11)
    ]

    var body: some View {
        ZStack {
            ForEach(Array(sparks.enumerated()), id: \.offset) { index, spark in
                Image(systemName: spark.symbol)
                    .font(.system(size: spark.size, weight: .bold))
                    .foregroundStyle(spark.color)
                    .offset(
                        x: isActive ? cos(spark.angle * .pi / 180) * spark.distance : 0,
                        y: isActive ? sin(spark.angle * .pi / 180) * spark.distance : 0
                    )
                    .scaleEffect(isActive ? 1 : 0.2)
                    .opacity(isActive ? 1 : 0)
                    .animation(
                        .spring(response: 0.55, dampingFraction: 0.62).delay(Double(index) * 0.03),
                        value: isActive
                    )
            }
        }
    }
}

#Preview {
    ReadingCompleteView(
        readingTitle: "The desire for God",
        dayNumber: 1,
        sourceURL: CatechismSource.defaultPage,
        onContinue: {}
    )
    .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
