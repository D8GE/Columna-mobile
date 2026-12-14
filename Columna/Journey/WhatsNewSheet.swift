import SwiftUI

enum WhatsNewAnnouncement {
    static let seenWhatsNewKey = "hasSeenBibleReaderWhatsNew"
    static let seenSwitchTipKey = "hasSeenReadingSwitchTip"

    static func shouldAutoPresentWhatsNew(in defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: JourneyProgress.onboardingKey)
            && !defaults.bool(forKey: seenWhatsNewKey)
    }

    static func shouldPresentSwitchTip(in defaults: UserDefaults = .standard) -> Bool {
        !defaults.bool(forKey: seenSwitchTipKey)
    }

    static func markWhatsNewSeen(in defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: seenWhatsNewKey)
    }

    static func markSwitchTipSeen(in defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: seenSwitchTipKey)
    }

    /// Brand-new users finishing onboarding do not need the update announcement
    /// or its follow-up toolbar callout; they can still view What's New in Settings.
    static func markSeenForNewUser(in defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: seenWhatsNewKey)
        defaults.set(true, forKey: seenSwitchTipKey)
    }
}

struct WhatsNewSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(ReadingText.storageKey) private var readingTextRaw = ReadingText.catechism.rawValue

    var onSwitchToBible: () -> Void

    private var isReadingBible: Bool {
        ReadingText(rawValue: readingTextRaw) == .bible
    }

    private struct Feature: Identifiable {
        let symbol: String
        let title: String
        let detail: String
        var id: String { title }
    }

    private let features: [Feature] = [
        Feature(
            symbol: "book.closed.fill",
            title: "Douay-Rheims Bible Reader",
            detail: "Read Sacred Scripture chapter by chapter in a calm, distraction-free reader designed for daily sittings."
        ),
        Feature(
            symbol: "slider.horizontal.3",
            title: "Set Your Daily Pace",
            detail: "Choose how many chapters each day’s sitting covers in Settings under Appearance, without losing your place."
        ),
        Feature(
            symbol: "text.book.closed",
            title: "Switch Anytime",
            detail: "Tap the book button in the top bar of the Journey page whenever you want to move between the Catechism and the Bible."
        ),
        Feature(
            symbol: "sparkles",
            title: "Other Fixes and Improvements",
            detail: "Added dark mode for the Catechism reader, full support for iPhone Duo, and a wide range of bug fixes."
        ),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    heroCard

                    VStack(spacing: 12) {
                        ForEach(features) { feature in
                            featureRow(feature)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .softTopScrollEdge()
            .scrollIndicators(.hidden)
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    Button {
                        ColumnaSound.tap.play()
                        onSwitchToBible()
                        dismiss()
                    } label: {
                        Text(isReadingBible ? "Return to Bible readings" : "Switch to Bible readings")
                    }
                    .buttonStyle(ColumnaPrimaryButtonStyle(pressHaptic: .impact(weight: .medium, intensity: 0.9)))
                    .accessibilityHint(
                        isReadingBible
                            ? "Returns to your Bible Journey."
                            : "Switches the Journey page to Bible readings."
                    )
                }
                .padding(.horizontal, 20)
                .padding(.top, 28)
                .padding(.bottom, 16)
                .background {
                    progressiveBottomBlur
                        .ignoresSafeArea(edges: .bottom)
                        .allowsHitTesting(false)
                }
            }
            .navigationTitle("What’s New")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                SheetDismissToolbarItem {
                    dismiss()
                }
            }
        }
        .tint(ColumnaPalette.bronze)
        .columnaSheetDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(ColumnaPalette.parchment)
    }

    private var progressiveBottomBlur: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: .black.opacity(0.4), location: 0.35),
                            .init(color: .black, location: 0.72),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            Rectangle()
                .fill(.regularMaterial)
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.2),
                            .init(color: .black.opacity(0.6), location: 0.58),
                            .init(color: .black, location: 0.92),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            LinearGradient(
                stops: [
                    .init(color: ColumnaPalette.parchment.opacity(0.0), location: 0.0),
                    .init(color: ColumnaPalette.parchment.opacity(0.55), location: 0.42),
                    .init(color: ColumnaPalette.parchment.opacity(0.92), location: 0.78),
                    .init(color: ColumnaPalette.parchment, location: 1.0),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(ColumnaPalette.onBronze.opacity(0.18))
                        .frame(width: 54, height: 54)
                    Image(systemName: ReadingText.bible.symbol)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(ColumnaPalette.onBronze)
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text("NEW IN COLUMNA")
                        .font(.caption2.weight(.bold))
                        .tracking(1.4)
                        .foregroundStyle(ColumnaPalette.onBronze.opacity(0.8))

                    Text("The Bible is here")
                        .font(.system(.title2, design: .rounded).weight(.heavy))
                        .foregroundStyle(ColumnaPalette.onBronze)
                }

                Spacer(minLength: 0)
            }

            Text("Columna now includes a complete Bible reader right alongside the Catechism, so you can walk through Scripture one sitting at a time.")
                .font(.subheadline)
                .foregroundStyle(ColumnaPalette.onBronze.opacity(0.92))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [ColumnaPalette.bronze, ColumnaPalette.bronzeDeep],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(ColumnaPalette.onBronze.opacity(0.18), lineWidth: 1)
        )
        .shadow(color: ColumnaPalette.bronzeEdge.opacity(0.24), radius: 10, y: 5)
        .accessibilityElement(children: .combine)
    }

    private func featureRow(_ feature: Feature) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(ColumnaPalette.bronze.opacity(0.16))
                    .frame(width: 40, height: 40)
                Image(systemName: feature.symbol)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.bronzeDeep)
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(feature.title)
                    .font(.headline)
                    .foregroundStyle(ColumnaPalette.ink)
                Text(feature.detail)
                    .font(.subheadline)
                    .foregroundStyle(ColumnaPalette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(16)
        .background(
            ColumnaPalette.surface,
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(ColumnaPalette.stone.opacity(0.55), lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }
}

struct ReadingSwitchTipPopover: View {
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: ReadingText.bible.symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.bronzeDeep)
                    .accessibilityHidden(true)

                Text("Switch readings here")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(ColumnaPalette.ink)
            }

            Text("Tap this button anytime to switch between the Catechism and the Bible.")
                .font(.footnote)
                .foregroundStyle(ColumnaPalette.inkMuted)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Spacer(minLength: 0)
                Button("Got it") {
                    ColumnaSound.tap.play()
                    onDismiss()
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(ColumnaPalette.bronzeDeep)
            }
            .padding(.top, 2)
        }
        .padding(16)
        .frame(width: 248, alignment: .leading)
        .background(ColumnaPalette.parchment)
        .presentationCompactAdaptation(.popover)
        .presentationBackground(ColumnaPalette.parchment)
    }
}

#Preview("What's New") {
    WhatsNewSheet(onSwitchToBible: {})
}

#Preview("Switch Tip") {
    ReadingSwitchTipPopover(onDismiss: {})
        .padding()
        .background(ColumnaPalette.parchmentDeep)
}
