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
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.prefersVerticalSheetChrome) private var prefersVerticalSheetChrome
    @AppStorage(ReadingText.storageKey) private var readingTextRaw = ReadingText.catechism.rawValue

    var onSwitchToBible: () -> Void

    private var isReadingBible: Bool {
        ReadingText(rawValue: readingTextRaw) == .bible
    }

    private var layout: WhatsNewLayout {
        .choosing(
            verticalBars: prefersVerticalSheetChrome,
            horizontalSizeClass: horizontalSizeClass,
            verticalSizeClass: verticalSizeClass
        )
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
            symbol: "widget.small",
            title: "Lock Screen & Home Screen Widgets",
            detail: "Add Columna to your Lock Screen or Home Screen to keep your streak in view and help you read every day."
        ),
        Feature(
            symbol: "sparkles",
            title: "Other Fixes and Improvements",
            detail: "Added dark mode for the Catechism reader, full support for iPhone Duo, and a wide range of bug fixes."
        ),
    ]

    var body: some View {
        let layout = self.layout

        NavigationStack {
            GeometryReader { proxy in
                let safe = proxy.safeAreaInsets

                ScrollView {
                    VStack(spacing: 0) {
                        versionHero(layout: layout, safeArea: safe)

                        VStack(alignment: .leading, spacing: layout.contentSpacing) {
                            heroCard

                            VStack(spacing: 12) {
                                ForEach(features) { feature in
                                    featureRow(feature)
                                }
                            }
                        }
                        .frame(maxWidth: layout.contentMaxWidth)
                        .frame(maxWidth: .infinity)
                        .padding(.leading, safe.leading + layout.horizontalPadding)
                        .padding(.trailing, safe.trailing + layout.horizontalPadding)
                        .padding(.top, layout.heroBottomOverlap)
                    }
                    .padding(.bottom, 24)
                }
                .ignoresSafeArea(edges: [.top, .horizontal])
            }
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
                    .frame(maxWidth: layout.contentMaxWidth)
                    .accessibilityHint(
                        isReadingBible
                            ? "Returns to your Bible Journey."
                            : "Switches the Journey page to Bible readings."
                    )
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, layout.horizontalPadding)
                .padding(.top, layout.ctaTopPadding)
                .padding(.bottom, layout.ctaBottomPadding)
                .background {
                    progressiveBottomBlur
                        .ignoresSafeArea(edges: .bottom)
                        .allowsHitTesting(false)
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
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

    private func versionHero(layout: WhatsNewLayout, safeArea: EdgeInsets) -> some View {
        let topInset = max(safeArea.top, layout.minimumHeroTopInset)
        let totalHeight = topInset + layout.heroMaxHeight

        return ZStack(alignment: .bottom) {
            ColumnaPalette.parchment

            Image("v1.5")
                .resizable()
                .scaledToFit()
                .frame(maxHeight: layout.heroMaxHeight)
                .padding(.top, topInset)
                .padding(.leading, safeArea.leading)
                .padding(.trailing, safeArea.trailing)
        }
        .frame(maxWidth: .infinity)
        .frame(height: totalHeight)
        .mask(
            LinearGradient(
                stops: [
                    .init(color: .black, location: 0.0),
                    .init(color: .black, location: 0.66),
                    .init(color: .black.opacity(0.65), location: 0.82),
                    .init(color: .clear, location: 1.0),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .background(alignment: .top) {
            // Keep top overscroll seamless when pulling down.
            ColumnaPalette.parchment
                .frame(height: 240)
                .offset(y: -240)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Columna Update 1.5")
        .accessibilityAddTraits(.isHeader)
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

private struct WhatsNewLayout: Equatable {
    var heroMaxHeight: CGFloat
    var minimumHeroTopInset: CGFloat
    var heroBottomOverlap: CGFloat
    var contentSpacing: CGFloat
    var horizontalPadding: CGFloat
    var contentMaxWidth: CGFloat
    var ctaTopPadding: CGFloat
    var ctaBottomPadding: CGFloat

    static let standard = WhatsNewLayout(
        heroMaxHeight: 280,
        minimumHeroTopInset: 20,
        heroBottomOverlap: -16,
        contentSpacing: 20,
        horizontalPadding: 20,
        contentMaxWidth: .infinity,
        ctaTopPadding: 28,
        ctaBottomPadding: 16
    )

    /// Regular-height iPhone Duo poses with a vertical bar. Keeps the hero and the
    /// start of the feature card visible above the fold on the shorter cover canvas.
    static let duo = WhatsNewLayout(
        heroMaxHeight: 220,
        minimumHeroTopInset: 12,
        heroBottomOverlap: -14,
        contentSpacing: 16,
        horizontalPadding: 16,
        contentMaxWidth: .infinity,
        ctaTopPadding: 22,
        ctaBottomPadding: 14
    )

    /// Compact-height poses (e.g. landscape or tabletop/stand Duo poses).
    static let compactHeight = WhatsNewLayout(
        heroMaxHeight: 160,
        minimumHeroTopInset: 8,
        heroBottomOverlap: -10,
        contentSpacing: 14,
        horizontalPadding: 16,
        contentMaxWidth: 560,
        ctaTopPadding: 18,
        ctaBottomPadding: 12
    )

    /// Regular-width canvases (unfolded iPhone Duo inner display and iPad).
    static let regularWidth = WhatsNewLayout(
        heroMaxHeight: 260,
        minimumHeroTopInset: 16,
        heroBottomOverlap: -16,
        contentSpacing: 20,
        horizontalPadding: 24,
        contentMaxWidth: 560,
        ctaTopPadding: 28,
        ctaBottomPadding: 16
    )

    static func choosing(
        verticalBars: Bool,
        horizontalSizeClass: UserInterfaceSizeClass?,
        verticalSizeClass: UserInterfaceSizeClass?
    ) -> WhatsNewLayout {
        if verticalSizeClass == .compact {
            return .compactHeight
        }
        if verticalBars {
            return .duo
        }
        if horizontalSizeClass == .regular {
            return .regularWidth
        }
        return .standard
    }
}

#Preview("What's New (Light)") {
    WhatsNewSheet(onSwitchToBible: {})
        .preferredColorScheme(.light)
}

#Preview("What's New (Dark)") {
    WhatsNewSheet(onSwitchToBible: {})
        .preferredColorScheme(.dark)
}

#Preview("Switch Tip") {
    ReadingSwitchTipPopover(onDismiss: {})
        .padding()
        .background(ColumnaPalette.parchmentDeep)
}
