//
//  JourneyView.swift
//  Columna
//
//  Visual target: Docs/references/journey-vibe-ref.jpeg (Jacob’s original Duo
//  Math screenshot; MD5 124449bf50466ec31645cf303a5d17cc). Columna
//  parchment/bronze, not Duo pink. Tapping a sitting opens a lesson callout;
//  the next unfinished day can start, finished days can be reread, and
//  completing a sitting unlocks the one after. Nodes on the path are every
//  sitting in the current CCC part (four in the Prologue, then each sitting
//  in Christian Prayer, and so on).
//

import SwiftData
import SwiftUI

struct JourneyView: View {
    @State private var presentedLink: CatechismLink?
    @State private var selectedLessonDay: JourneyDay?
    @State private var showingSettings = false
    @State private var showingStreak = false
    @State private var showingPillars = false
    @State private var showingGraceSheet = false
    @State private var startReadingAfterGrace = false
    @Namespace private var pillarsZoom
    /// Seeded from persisted progress so the path is already resting on today
    /// the first time it is laid out — no scroll happens at launch.
    @State private var scrollPosition: ScrollPosition
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(JourneyProgress.startDateKey) private var startTimestamp: Double = 0
    @AppStorage(JourneyProgress.completedDayKey) private var completedDay = 0
    @AppStorage(JourneyPartOrder.prayerFirstKey) private var startsWithChristianPrayer = true
    @AppStorage(ReadingStreak.completionDaysKey) private var completionDaysRaw = ""
    @AppStorage(ReadingStreak.gracePromptDayKey) private var gracePromptDay = ""

    /// Space above the winding path inside the scroll view.
    private static let pathTopPadding: CGFloat = 12

    /// How far below the visible top today’s node center rests. Leaves room
    /// for the breathing focus ring and a little parchment above it.
    private static let todayLead: CGFloat = 128

    init() {
        let offset = Self.restingOffset(completedDay: JourneyProgress.completedDay())
        _scrollPosition = State(initialValue: ScrollPosition(y: offset))
    }

    private var displayedStreak: Int {
        ReadingStreak.currentCount(stored: completionDaysRaw)
    }

    private var currentDayNumber: Int {
        min(completedDay + 1, max(CatechismCatalog.days.count, 1))
    }

    private var chronologicalDays: [JourneyDay] {
        JourneyDay.visiblePath(completedDay: completedDay)
    }

    /// Past week at the top, today in the middle, remaining section below.
    private var pathDays: [JourneyDay] {
        chronologicalDays
    }

    private var today: JourneyDay? {
        chronologicalDays.first(where: \.isCurrent)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                JourneyWindingPath(
                    days: pathDays,
                    selectedDayNumber: selectedLessonDay?.number,
                    onSelect: { day in
                        withAnimation(.snappy(duration: 0.22)) {
                            if selectedLessonDay?.number == day.number {
                                selectedLessonDay = nil
                            } else {
                                selectedLessonDay = day
                            }
                        }
                    },
                    onDismiss: {
                        withAnimation(.snappy(duration: 0.22)) {
                            selectedLessonDay = nil
                        }
                    },
                    onStart: { day in
                        guard day.isCurrent || day.isCompleted else { return }
                        startReading(day)
                    }
                )
                .padding(.top, Self.pathTopPadding)
                .padding(.bottom, 80)
            }
            .scrollPosition($scrollPosition)
            .scrollIndicators(.hidden)
            .scrollEdgeEffectStyle(.soft, for: .top)
            .safeAreaBar(edge: .top, spacing: 0) {
                NavigationLink {
                    SectionsView(completedDay: completedDay)
                } label: {
                    header
                }
                .buttonStyle(SectionPillButtonStyle(playsPressHaptic: true))
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity)
            }
            .onChange(of: currentDayNumber) {
                selectedLessonDay = nil
                scrollToCurrentLesson()
            }
            .onChange(of: startsWithChristianPrayer) {
                completedDay = JourneyProgress.completedDay()
                selectedLessonDay = nil
                scrollToCurrentLesson()
            }
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }

                ToolbarSpacer(.fixed, placement: .topBarLeading)

                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showingStreak = true
                    } label: {
                        HStack(spacing: 6) {
                            Text(Image(systemName: "flame.fill"))
                            Text("\(displayedStreak)")
                                .monospacedDigit()
                                .contentTransition(.numericText(value: Double(displayedStreak)))
                                .animation(.snappy(duration: 0.22), value: displayedStreak)
                        }
                        .fixedSize()
                    }
                    .labelStyle(.titleAndIcon)
                    .accessibilityLabel(streakAccessibility)
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingPillars = true
                    } label: {
                        Image(systemName: "building.classical.columns.fill")
                    }
                    .matchedTransitionSource(id: "pillars", in: pillarsZoom)
                    .accessibilityLabel("Pillars")
                    .accessibilityHint("Opens the four parts of the Catechism.")
                }
            }
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView()
        }
        .sheet(isPresented: $showingStreak) {
            StreakSheet()
        }
        .sheet(isPresented: $showingPillars) {
            PillarsView()
                .navigationTransition(.zoom(sourceID: "pillars", in: pillarsZoom))
                .presentationDetents([.large])
                .presentationBackground(ColumnaPalette.parchment)
        }
        .sheet(isPresented: $showingGraceSheet, onDismiss: {
            if startReadingAfterGrace {
                startReadingAfterGrace = false
                startAvailableReading()
            }
        }) {
            StreakGraceSheet(streak: displayedStreak) {
                startReadingAfterGrace = true
                showingGraceSheet = false
            }
        }
        .fullScreenCover(item: $presentedLink) { link in
            CatechismReaderView(
                url: link.url,
                readingTitle: link.title,
                dayNumber: link.dayNumber,
                canonicalDay: link.canonicalDay
            )
                .presentationBackground(ColumnaPalette.parchment)
        }
        .onAppear {
            if startTimestamp == 0 {
                JourneyProgress.markJourneyStartedIfNeeded()
                startTimestamp = JourneyProgress.startDate().timeIntervalSince1970
            }
            completedDay = JourneyProgress.completedDay()
            considerGracePrompt()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                considerGracePrompt()
            }
        }
        .onChange(of: showingSettings) { _, shown in
            if !shown { considerGracePrompt() }
        }
        .onChange(of: showingStreak) { _, shown in
            if !shown { considerGracePrompt() }
        }
        .onChange(of: showingPillars) { _, shown in
            if !shown { considerGracePrompt() }
        }
        .onChange(of: presentedLink) { _, link in
            if link == nil { considerGracePrompt() }
        }
    }

    private func startAvailableReading() {
        guard let today else { return }
        startReading(today)
    }

    private func startReading(_ day: JourneyDay) {
        selectedLessonDay = nil
        presentedLink = CatechismLink(
            url: CatechismSource.url(forDay: day.number),
            title: day.title,
            dayNumber: day.number,
            canonicalDay: CatechismCatalog.day(day.number)?.canonicalDay
        )
    }

    /// Once per local day, after a single missed sitting.
    private func considerGracePrompt() {
        guard presentedLink == nil else { return }
        guard !showingSettings, !showingStreak, !showingPillars, !showingGraceSheet else { return }
        let snapshot = ReadingStreak.snapshot(stored: completionDaysRaw)
        guard snapshot.isInGracePeriod else { return }
        let todayKey = ReadingStreak.dayKey(for: .now)
        guard gracePromptDay != todayKey else { return }
        gracePromptDay = todayKey
        showingGraceSheet = true
    }

    /// Content offset that rests today’s node just under the section pill.
    /// Derived from the same layout constants the path draws with, so it is
    /// correct before the first layout pass. Near the end of the path the
    /// scroll view clamps to its maximum offset instead of overscrolling.
    private static func restingOffset(completedDay: Int) -> CGFloat {
        let days = JourneyDay.visiblePath(completedDay: completedDay)
        let frontier = min(completedDay + 1, max(CatechismCatalog.days.count, 1))
        guard let index = days.firstIndex(where: { $0.number == frontier }) else { return 0 }
        let centerY = pathTopPadding + JourneyWindingPath.nodeCenterY(index: index)
        return max(0, centerY - todayLead)
    }

    /// After a sitting is completed the path window shifts and the next day
    /// glides into place.
    private func scrollToCurrentLesson() {
        let offset = Self.restingOffset(completedDay: completedDay)
        withAnimation(.snappy(duration: 0.5)) {
            scrollPosition.scrollTo(y: offset)
        }
    }

    private var streakAccessibility: String {
        let unit = displayedStreak == 1 ? "day" : "days"
        return "\(displayedStreak) \(unit) streak. Opens streak details."
    }

    /// Duo-style unit banner — the rounded hill at the top of the path.
    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text((today?.part ?? "Journey").uppercased())
                    .font(.caption.weight(.bold))
                    .tracking(1.4)
                    .foregroundStyle(ColumnaPalette.onBronze.opacity(0.82))
                Text(today.map { "Day \($0.number) · \($0.sectionRangeLabel)" } ?? "Journey")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(ColumnaPalette.onBronze)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.bold))
                .foregroundStyle(ColumnaPalette.onBronze.opacity(0.75))
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
        .background(
            Capsule(style: .continuous)
                .fill(ColumnaPalette.bronzeDeep)
        )
        .overlay {
            Capsule(style: .continuous)
                .stroke(ColumnaPalette.bronzeEdge, lineWidth: 1.75)
        }
        .contentShape(Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(headerAccessibility)
        .accessibilityHint("Opens the Catechism sections list.")
        .accessibilityAddTraits(.isButton)
    }

    private var headerAccessibility: String {
        guard let today else { return "Catechism sections" }
        return "\(today.part). Day \(today.number), \(today.sectionRangeLabel), \(today.title)."
    }
}

private struct JourneyWindingPath: View {
    let days: [JourneyDay]
    let selectedDayNumber: Int?
    let onSelect: (JourneyDay) -> Void
    let onDismiss: () -> Void
    let onStart: (JourneyDay) -> Void

    /// Duo Math packs nodes tightly; keep this airier.
    static let spacing: CGFloat = 156
    private var spacing: CGFloat { Self.spacing }
    private let amplitude: CGFloat = 96

    /// Vertical center of the node at `index`, in the path’s own coordinates.
    static func nodeCenterY(index: Int) -> CGFloat {
        CGFloat(index) * spacing + spacing / 2
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let positions = days.indices.map { index -> CGPoint in
                CGPoint(x: xPosition(index: CGFloat(index), width: width), y: Self.nodeCenterY(index: index))
            }

            ZStack(alignment: .topLeading) {
                pathStroke(width: width, from: positions.first?.y ?? 0, to: positions.last?.y ?? 0)
                    .stroke(
                        ColumnaPalette.stone.opacity(0.55),
                        style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
                    )

                quoteLayer(positions: positions, width: width)

                if selectedDayNumber != nil {
                    Color.clear
                        .contentShape(Rectangle())
                        .frame(width: width, height: geo.size.height)
                        .onTapGesture(perform: onDismiss)
                        .accessibilityHidden(true)
                }

                ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                    JourneyDayNode(day: day) {
                        onSelect(day)
                    }
                    .position(positions[index])
                    .zIndex(day.number == selectedDayNumber ? 1 : 0)
                    .animation(nil, value: width)
                }

                calloutLayer(positions: positions, width: width)
            }
        }
        .frame(height: pathHeight)
        .frame(maxWidth: .infinity)
    }

    private var pathHeight: CGFloat {
        // Room for today’s focus rings past the last node’s center.
        max(CGFloat(days.count) * spacing, 280) + 20
    }

    private func pathStroke(width: CGFloat, from startY: CGFloat, to endY: CGFloat) -> Path {
        Path { path in
            let travel = endY - startY
            guard travel > 0 else { return }
            let samples = max(days.count * 24, 24)
            for step in 0...samples {
                let t = CGFloat(step) / CGFloat(samples)
                let y = startY + travel * t
                let point = CGPoint(x: xPosition(index: (y - spacing / 2) / spacing, width: width), y: y)
                if step == 0 {
                    path.move(to: point)
                } else {
                    path.addLine(to: point)
                }
            }
        }
    }

    @ViewBuilder
    private func quoteLayer(positions: [CGPoint], width: CGFloat) -> some View {
        ForEach(quotePlacements(positions: positions, width: width)) { placement in
            JourneyPathQuote(
                quote: placement.quote,
                width: placement.width,
                leading: placement.leading
            )
            .position(placement.center)
            .opacity(selectedDayNumber == nil ? 1 : 0.38)
            .allowsHitTesting(false)
            .accessibilityHidden(selectedDayNumber != nil)
            .animation(nil, value: width)
        }
    }

    private func quotePlacements(positions: [CGPoint], width: CGFloat) -> [JourneyPathQuotePlacement] {
        let margin: CGFloat = 22
        let pathClearance: CGFloat = 52
        let minWidth: CGFloat = 96
        let maxWidth: CGFloat = 168
        let center = width / 2

        var pockets: [(start: Int, end: Int, pathOnRight: Bool)] = []
        for index in days.indices {
            let pathOnRight = positions[index].x >= center
            if let last = pockets.last, last.pathOnRight == pathOnRight, last.end == index - 1 {
                pockets[pockets.count - 1].end = index
            } else {
                pockets.append((index, index, pathOnRight))
            }
        }

        var sectionPocketCount: [Int: Int] = [:]
        return pockets.compactMap { pocket -> JourneyPathQuotePlacement? in
            guard pocket.end > pocket.start else { return nil }

            let midIndex = (pocket.start + pocket.end) / 2
            let ownerDay = days[midIndex]
            guard ownerDay.isOnCurriculum else { return nil }

            let sectionStart = ((ownerDay.number - 1) / JourneyDay.courseSectionLength)
                * JourneyDay.courseSectionLength + 1
            let quoteIndex = sectionPocketCount[sectionStart, default: 0]
            sectionPocketCount[sectionStart] = quoteIndex + 1
            guard let quote = JourneyQuoteCatalog.quote(forDay: ownerDay.number, pocketIndex: quoteIndex) else {
                return nil
            }

            let startY = positions[pocket.start].y
            let endY = positions[pocket.end].y
            // Sit in the body of the pocket, a little below center.
            let quoteY = startY + (endY - startY) * 0.62
            let pathX = xPosition(index: (quoteY - spacing / 2) / spacing, width: width)
            let pocketWidth = pocket.pathOnRight
                ? pathX - pathClearance - margin
                : width - margin - (pathX + pathClearance)
            guard pocketWidth >= minWidth else { return nil }

            let quoteWidth = min(pocketWidth, maxWidth)
            let centerX = pocket.pathOnRight
                ? margin + quoteWidth / 2
                : width - margin - quoteWidth / 2
            return JourneyPathQuotePlacement(
                id: ownerDay.number,
                quote: quote,
                center: CGPoint(x: centerX, y: quoteY),
                width: quoteWidth,
                leading: pocket.pathOnRight
            )
        }
    }

    @ViewBuilder
    private func calloutLayer(positions: [CGPoint], width: CGFloat) -> some View {
        if let selected = days.first(where: { $0.number == selectedDayNumber }),
           let index = days.firstIndex(of: selected) {
            let node = positions[index]
            let calloutWidth: CGFloat = 252
            let halfCallout: CGFloat = 86
            let placeBelow = shouldPlaceCalloutBelow(index: index, nodeY: node.y)
            let calloutX = clampedCalloutX(nodeX: node.x, width: width, calloutWidth: calloutWidth)
            let calloutY = calloutCenterY(nodeY: node.y, day: selected, placeBelow: placeBelow)

            LessonStartCallout(
                day: selected,
                caretOffset: node.x - calloutX,
                caretOnTop: placeBelow,
                onStart: { onStart(selected) }
            )
            .frame(width: calloutWidth)
            .offset(x: calloutX - calloutWidth / 2, y: calloutY - halfCallout)
            .zIndex(2)
            .transition(.scale(scale: 0.86, anchor: placeBelow ? .top : .bottom).combined(with: .opacity))
        }
    }

    private func xPosition(index: CGFloat, width: CGFloat) -> CGFloat {
        width / 2 + sin(index * 0.78 + 0.35) * amplitude
    }

    private func shouldPlaceCalloutBelow(index: Int, nodeY: CGFloat) -> Bool {
        let remaining = pathHeight - nodeY
        if remaining < 196 { return false }
        if nodeY < 168 { return true }
        return index < days.count - 2
    }

    private func clampedCalloutX(nodeX: CGFloat, width: CGFloat, calloutWidth: CGFloat) -> CGFloat {
        let half = calloutWidth / 2
        let margin: CGFloat = 16
        return min(max(nodeX, half + margin), width - half - margin)
    }

    private func calloutCenterY(nodeY: CGFloat, day: JourneyDay, placeBelow: Bool) -> CGFloat {
        let nodeRadius: CGFloat = day.isCurrent ? 61 : 40
        let halfCallout: CGFloat = 86
        let gap: CGFloat = 10
        let delta = nodeRadius + gap + halfCallout
        return nodeY + (placeBelow ? delta : -delta)
    }
}

private struct JourneyDayButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .sensoryFeedback(trigger: configuration.isPressed) { _, pressed in
                pressed ? .selection : nil
            }
    }
}

private struct JourneyPathQuotePlacement: Identifiable {
    let id: Int
    let quote: JourneyQuote
    let center: CGPoint
    let width: CGFloat
    let leading: Bool
}

private struct JourneyPathQuote: View {
    let quote: JourneyQuote
    let width: CGFloat
    let leading: Bool

    var body: some View {
        VStack(alignment: leading ? .leading : .trailing, spacing: 6) {
            Text("“\(quote.text)”")
                .font(.system(size: 21, weight: .regular, design: .serif).italic())
                .foregroundStyle(ColumnaPalette.bronze.opacity(0.92))
                .multilineTextAlignment(leading ? .leading : .trailing)
                .minimumScaleFactor(0.62)
                .lineLimit(4)

            if let source = quote.source {
                Text(source)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(ColumnaPalette.inkMuted.opacity(0.72))
                    .multilineTextAlignment(leading ? .leading : .trailing)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
        }
        .frame(width: width, height: 118, alignment: leading ? .leading : .trailing)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibility)
    }

    private var accessibility: String {
        if let source = quote.source {
            return "\(quote.text). \(source)."
        }
        return quote.text
    }
}

private struct JourneyDayNode: View {
    let day: JourneyDay
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if day.isInteractive {
                Button(action: action) { node }
                    .buttonStyle(JourneyDayButtonStyle())
            } else {
                node
                    .allowsHitTesting(false)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility)
        .accessibilityHint(day.isInteractive ? "Shows the lesson menu." : "")
        .accessibilityAddTraits(day.isInteractive ? .isButton : [])
        .accessibilityHidden(!day.isOnCurriculum && !day.isCurrent)
    }

    private var node: some View {
        ZStack {
            Circle()
                .fill(fill)
                .frame(width: glyphDiameter, height: glyphDiameter)
                .shadow(
                    color: isAccented ? ColumnaPalette.bronze.opacity(0.5) : .clear,
                    radius: isAccented ? 14 : 0,
                    y: 5
                )

            if showsCompletionCheck {
                Image(systemName: "checkmark")
                    .font(.system(size: isAccented ? 34 : 28, weight: .bold, design: .rounded))
                    .foregroundStyle(glyphColor)
                    .accessibilityHidden(true)
            } else {
                Text("\(day.number)")
                    .font(.system(size: isAccented ? 34 : 28, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(glyphColor)
            }
        }
        .overlay {
            if day.isCurrent {
                currentFocusRing
            }
        }
    }

    /// Outer ring that breathes in place. Drawn on a timeline so layout
    /// position is never part of an animation transaction.
    @ViewBuilder
    private var currentFocusRing: some View {
        let ring = Circle()
            .stroke(ColumnaPalette.bronze.opacity(0.85), lineWidth: 4)

        if reduceMotion {
            ring
                .frame(width: 122, height: 122)
                .allowsHitTesting(false)
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
                let cycle = 2.6
                let time = context.date.timeIntervalSinceReferenceDate
                let breath = (sin(time * .pi * 2 / cycle) + 1) / 2
                ring
                    .frame(width: 122, height: 122)
                    .scaleEffect(1.0 + 0.14 * breath)
                    .opacity(1.0 - 0.72 * breath)
            }
            .frame(width: 122, height: 122)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// Completed curriculum days share today’s fill, without the focus rings.
    private var isAccented: Bool {
        day.isCurrent || showsCompletionCheck
    }

    /// Past sittings keep their curriculum number in the path; only the glyph changes.
    private var showsCompletionCheck: Bool {
        day.isCompleted && day.isOnCurriculum
    }

    private var glyphDiameter: CGFloat {
        isAccented ? 88 : 80
    }

    private var fill: Color {
        if isAccented { return ColumnaPalette.bronze }
        return ColumnaPalette.stoneMuted
    }

    private var glyphColor: Color {
        if isAccented { return ColumnaPalette.parchment }
        return ColumnaPalette.inkOnStoneMuted
    }

    private var accessibility: String {
        if day.isCurrent {
            return "Day \(day.number), current sitting, \(day.sectionRangeLabel), \(day.title)."
        }
        if day.isOnCurriculum {
            if day.isCompleted {
                return "Day \(day.number), completed, \(day.sectionRangeLabel), \(day.title)."
            }
            return "Day \(day.number), upcoming, locked."
        }
        return "Locked day on the path."
    }
}

/// Duo-style lesson bubble on the path. The next unfinished sitting can start,
/// finished sittings can be reread, and later sittings stay locked.
private struct LessonStartCallout: View {
    let day: JourneyDay
    let caretOffset: CGFloat
    let caretOnTop: Bool
    let onStart: () -> Void

    private enum Action {
        case start
        case read
        case locked

        var isOpenable: Bool { self != .locked }

        var buttonTitle: String {
            switch self {
            case .start: "Start"
            case .read: "Read"
            case .locked: "Locked"
            }
        }

        var accessibilityLabel: String {
            switch self {
            case .start: "Start this sitting"
            case .read: "Read this sitting"
            case .locked: "Locked"
            }
        }
    }

    private var action: Action {
        if day.isCurrent { return .start }
        if day.isCompleted { return .read }
        return .locked
    }

    private var available: Bool { action.isOpenable }

    var body: some View {
        VStack(spacing: 0) {
            if caretOnTop {
                caret
            }
            card
            if !caretOnTop {
                caret
            }
        }
        .compositingGroup()
        .shadow(color: .black.opacity(available ? 0.18 : 0.08), radius: 16, y: 8)
        .accessibilityElement(children: .contain)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(day.title)
                .font(.headline.weight(.bold))
                .foregroundStyle(available ? ColumnaPalette.onBronze : ColumnaPalette.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            Text("Day \(day.number) · \(day.sectionRangeLabel)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(
                    available
                        ? ColumnaPalette.onBronze.opacity(0.78)
                        : ColumnaPalette.inkMuted
                )

            Button(action: onStart) {
                Text(action.buttonTitle)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(
                        available ? ColumnaPalette.bronzeDeep : ColumnaPalette.ink
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        Capsule(style: .continuous)
                            .fill(available ? ColumnaPalette.onBronze : ColumnaPalette.parchmentDeep)
                    )
            }
            .buttonStyle(
                SectionPillButtonStyle(
                    lip: available ? ColumnaPalette.bronzeEdge : ColumnaPalette.stone
                )
            )
            .disabled(!available)
            .accessibilityLabel(action.accessibilityLabel)
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(available ? ColumnaPalette.bronzeDeep : ColumnaPalette.stone)
        )
    }

    private var caret: some View {
        LessonCalloutCaret(pointingDown: !caretOnTop)
            .fill(available ? ColumnaPalette.bronzeDeep : ColumnaPalette.stone)
            .frame(width: 22, height: 11)
            .offset(x: caretOffset)
    }
}

private struct LessonCalloutCaret: Shape {
    var pointingDown: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        if pointingDown {
            path.move(to: CGPoint(x: 0, y: 0))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.maxX, y: 0))
        } else {
            path.move(to: CGPoint(x: 0, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.midX, y: 0))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        }
        path.closeSubpath()
        return path
    }
}

#Preview {
    JourneyView()
        .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
