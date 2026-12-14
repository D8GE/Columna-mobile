import SwiftUI

struct OnboardingBibleChaptersStep: View {
    let onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var selectorNamespace
    @State private var selectedChapters: Int

    init(onContinue: @escaping () -> Void) {
        self.onContinue = onContinue
        _selectedChapters = State(initialValue: BibleChaptersPerDay.current())
    }

    private var plan: [CurriculumDay] {
        BibleCatalog.days(chaptersPerDay: selectedChapters)
    }

    private var firstSittingTitle: String {
        plan.first?.title ?? "Genesis 1–\(selectedChapters)"
    }

    private var totalSittings: Int {
        plan.count
    }

    private var paceProfile: BiblePaceProfile {
        BiblePaceProfile(chaptersPerDay: selectedChapters)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    VStack(spacing: 10) {
                        Text("How much Scripture each day?")
                            .font(.title.weight(.semibold))
                            .foregroundStyle(ColumnaPalette.ink)
                            .multilineTextAlignment(.center)
                        Text("Choose how many Bible chapters each day’s sitting covers. You can adjust this later in Settings.")
                            .font(.body)
                            .foregroundStyle(ColumnaPalette.inkMuted)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 28)
                    .padding(.top, 20)

                    paceCard
                        .padding(.horizontal, 24)
                        .padding(.top, 26)

                    chapterSelector
                        .padding(.horizontal, 24)
                        .padding(.top, 20)
                }
                .padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)

            Button("Continue") {
                ColumnaSound.tap.play()
                BibleCourse.setChaptersPerDay(selectedChapters)
                onContinue()
            }
            .buttonStyle(ColumnaPrimaryButtonStyle.onboarding)
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .sensoryFeedback(.selection, trigger: selectedChapters)
    }

    private var paceCard: some View {
        VStack(spacing: 18) {
            HStack(spacing: 10) {
                Image(systemName: "book.closed.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(ColumnaPalette.bronzeDeep)
                    .frame(width: 34, height: 34)
                    .background(ColumnaPalette.bronze.opacity(0.16), in: Circle())
                    .accessibilityHidden(true)

                Text(paceProfile.label.uppercased())
                    .font(.caption.weight(.bold))
                    .tracking(1.3)
                    .foregroundStyle(ColumnaPalette.bronzeDeep)
                    .contentTransition(.opacity)

                Spacer(minLength: 0)

                if selectedChapters == BibleChaptersPerDay.defaultValue {
                    Text("Recommended")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(ColumnaPalette.bronzeDeep)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(ColumnaPalette.bronze.opacity(0.16), in: Capsule())
                        .transition(.opacity.combined(with: .scale(scale: 0.92)))
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(selectedChapters)")
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .foregroundStyle(ColumnaPalette.ink)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(selectedChapters)))

                Text(selectedChapters == 1 ? "chapter a day" : "chapters a day")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.inkMuted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)

            Rectangle()
                .fill(ColumnaPalette.stone.opacity(0.35))
                .frame(height: 1)

            HStack(spacing: 0) {
                metricColumn(
                    label: "First sitting",
                    value: firstSittingTitle
                )

                Rectangle()
                    .fill(ColumnaPalette.stone.opacity(0.35))
                    .frame(width: 1, height: 34)

                metricColumn(
                    label: "Whole Bible",
                    value: "\(totalSittings) sittings · \(paceProfile.durationLabel)"
                )
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(ColumnaPalette.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(ColumnaPalette.stone.opacity(0.6), lineWidth: 1.25)
        )
        .animation(reduceMotion ? nil : .snappy(duration: 0.28), value: selectedChapters)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(selectedChapters) \(selectedChapters == 1 ? "chapter" : "chapters") a day, \(paceProfile.label). First sitting: \(firstSittingTitle). Whole Bible: \(totalSittings) sittings, \(paceProfile.durationAccessibilityLabel)."
        )
    }

    private func metricColumn(label: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(label.uppercased())
                .font(.caption2.weight(.bold))
                .tracking(0.8)
                .foregroundStyle(ColumnaPalette.inkMuted)

            Text(value)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(ColumnaPalette.ink)
                .monospacedDigit()
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 6)
    }

    private var chapterSelector: some View {
        HStack(spacing: 6) {
            ForEach(BibleChaptersPerDay.range, id: \.self) { count in
                let isSelected = selectedChapters == count
                Button {
                    guard selectedChapters != count else { return }
                    ColumnaSound.tap.play()
                    withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.78)) {
                        selectedChapters = count
                    }
                    BibleCourse.setChaptersPerDay(count)
                } label: {
                    Text("\(count)")
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(isSelected ? ColumnaPalette.onBronze : ColumnaPalette.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: [ColumnaPalette.bronze, ColumnaPalette.bronzeDeep],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                                    .matchedGeometryEffect(id: "chapterSelection", in: selectorNamespace)
                            }
                        }
                        .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(count) \(count == 1 ? "chapter" : "chapters") per day")
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(6)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(ColumnaPalette.surface.opacity(0.65))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(ColumnaPalette.stone.opacity(0.6), lineWidth: 1.25)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Chapters per day")
    }
}

private struct BiblePaceProfile {
    let chaptersPerDay: Int

    var label: String {
        switch chaptersPerDay {
        case 1: "Unhurried"
        case 2: "Steady"
        case 3: "Balanced"
        case 4: "Full"
        default: "Deep"
        }
    }

    var durationLabel: String {
        switch chaptersPerDay {
        case 1: "~3½ yrs"
        case 2: "~2 yrs"
        case 3: "~16 mo"
        case 4: "~1 yr"
        default: "~11 mo"
        }
    }

    var durationAccessibilityLabel: String {
        switch chaptersPerDay {
        case 1: "about three and a half years"
        case 2: "about two years"
        case 3: "about sixteen months"
        case 4: "about one year"
        default: "about eleven months"
        }
    }
}

#Preview {
    OnboardingBibleChaptersStep(onContinue: {})
        .background(ColumnaPalette.parchment)
}
