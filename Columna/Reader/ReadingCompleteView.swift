import SwiftData
import SwiftUI

struct ReadingCompleteView: View {
    let readingTitle: String?
    let dayNumber: Int?
    let sourceURL: URL
    let earnedXP: Int
    let elapsedTime: TimeInterval
    let onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    private var suggestedTitle: String {
        ReadingReflectionCopy.suggestedTitle(readingTitle: readingTitle, dayNumber: dayNumber)
    }

    private static func elapsedClock(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval.rounded()))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }

    private static func elapsedSpoken(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval.rounded()))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        var parts: [String] = []
        if hours > 0 {
            parts.append("\(hours) \(hours == 1 ? "hour" : "hours")")
        }
        if minutes > 0 {
            parts.append("\(minutes) \(minutes == 1 ? "minute" : "minutes")")
        }
        if seconds > 0 || parts.isEmpty {
            parts.append("\(seconds) \(seconds == 1 ? "second" : "seconds")")
        }
        return parts.joined(separator: " ") + " reading time"
    }

    var body: some View {
        celebrationContent
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ColumnaPalette.parchment.ignoresSafeArea())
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
            .accessibilityAddTraits(.isModal)
    }

    private var celebrationContent: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 8)

            heroBadge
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
            }
            .padding(.horizontal, 28)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 18)

            HStack(spacing: 10) {
                CompleteStatChip(symbol: "star.fill", label: "XP", value: "+\(earnedXP)")
                CompleteStatChip(
                    symbol: "clock.fill",
                    label: "Time",
                    value: Self.elapsedClock(elapsedTime),
                    accessibilityLabel: Self.elapsedSpoken(elapsedTime)
                )
            }
            .padding(.top, 28)
            .padding(.horizontal, 24)
            .opacity(appeared ? 1 : 0)

            if let readingTitle, !readingTitle.isEmpty {
                Text(dayNumber.map { "Day \($0)  ·  \(readingTitle)" } ?? readingTitle)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(ColumnaPalette.bronzeDeep)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(ColumnaPalette.bronze.opacity(0.16), in: Capsule(style: .continuous))
                    .padding(.top, 18)
                    .padding(.horizontal, 28)
                    .opacity(appeared ? 1 : 0)
            }

            Spacer(minLength: 20)

            ReadingFinishToolbar(
                suggestedTitle: suggestedTitle,
                dayNumber: dayNumber,
                sourceURL: sourceURL,
                continueHint: "Shows your progress in this reading.",
                onContinue: onContinue
            )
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

struct CompleteStatChip: View {
    let symbol: String
    let label: String
    let value: String
    var accessibilityLabel: String? = nil

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.title2.weight(.semibold))
                .foregroundStyle(ColumnaPalette.bronzeDeep)
            Text(value)
                .font(.headline.weight(.bold))
                .foregroundStyle(ColumnaPalette.ink)
                .monospacedDigit()
            Text(label.uppercased())
                .font(.caption2.weight(.bold))
                .tracking(0.8)
                .foregroundStyle(ColumnaPalette.inkMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel ?? "\(value) \(label)")
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(ColumnaPalette.parchmentDeep)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(ColumnaPalette.stone, lineWidth: 1.5)
        )
        .padding(.bottom, 4)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(ColumnaPalette.stone)
        )
    }
}

enum ReadingReflectionCopy {
    static func suggestedTitle(readingTitle: String?, dayNumber: Int?) -> String {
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
}

struct ReadingFinishToolbar: View {
    let suggestedTitle: String
    let dayNumber: Int?
    let sourceURL: URL
    var continueHint = "Closes this sitting."
    let onContinue: () -> Void

    @State private var showingComposer = false
    @State private var didSaveReflection = false

    var body: some View {
        VStack(spacing: 0) {
            if didSaveReflection {
                Label("Saved to Reflections", systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.completed)
                    .padding(.bottom, 8)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            HStack(spacing: 12) {
                Button {
                    showingComposer = true
                } label: {
                    Image(systemName: "square.and.pencil")
                }
                .buttonStyle(ReflectionCircleButtonStyle())
                .accessibilityLabel(didSaveReflection ? "Add another reflection" : "Add a reflection")
                .accessibilityHint("Writes a note that is saved in Reflections.")

                Button("Continue") {
                    ColumnaSound.tap.play()
                    onContinue()
                }
                .buttonStyle(ColumnaPrimaryButtonStyle())
                .accessibilityHint(continueHint)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .animation(.snappy, value: didSaveReflection)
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
    }
}

private struct ReflectionCircleButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    private let lipDepth: CGFloat = 4
    private let diameter: CGFloat = 56

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title3.weight(.semibold))
            .foregroundStyle(ColumnaPalette.ink)
            .frame(width: diameter, height: diameter)
            .background(Circle().fill(ColumnaPalette.parchmentDeep))
            .overlay(Circle().stroke(ColumnaPalette.stone, lineWidth: 1.5))
            .offset(y: configuration.isPressed ? lipDepth : 0)
            .padding(.bottom, lipDepth)
            .background(Circle().fill(ColumnaPalette.stone))
            .contentShape(Circle())
            .opacity(isEnabled ? 1 : 0.45)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

struct CelebrationBurst: View {
    let isActive: Bool
    @State private var isFalling = false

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
                let radians = spark.angle * .pi / 180
                let drift = CGFloat((index % 2 == 0) ? 1 : -1) * (10 + CGFloat(index % 4) * 6)

                Image(systemName: spark.symbol)
                    .font(.system(size: spark.size, weight: .bold))
                    .foregroundStyle(spark.color)
                    .offset(
                        x: (isActive ? cos(radians) * spark.distance : 0) + (isFalling ? drift : 0),
                        y: (isActive ? sin(radians) * spark.distance : 0) + (isFalling ? 150 + CGFloat(index % 3) * 18 : 0)
                    )
                    .scaleEffect(isFalling ? 0.35 : (isActive ? 1 : 0.2))
                    .opacity(isFalling ? 0 : (isActive ? 1 : 0))
                    .rotationEffect(.degrees(isFalling ? Double(index) * 22 - 40 : 0))
                    .animation(
                        .spring(response: 0.55, dampingFraction: 0.62).delay(Double(index) * 0.03),
                        value: isActive
                    )
                    .animation(
                        .easeIn(duration: 0.62 + Double(index % 4) * 0.07).delay(Double(index) * 0.035),
                        value: isFalling
                    )
            }
        }
        .task(id: isActive) {
            guard isActive else {
                isFalling = false
                return
            }
            try? await Task.sleep(for: .milliseconds(720))
            isFalling = true
        }
    }
}

#Preview {
    ReadingCompleteView(
        readingTitle: "The desire for God",
        dayNumber: 1,
        sourceURL: CatechismSource.defaultPage,
        earnedXP: 15,
        elapsedTime: 192,
        onContinue: {}
    )
    .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
