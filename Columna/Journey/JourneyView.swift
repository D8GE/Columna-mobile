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
    @State private var presentedBible: BibleReading?
    @State private var selectedLessonDay: JourneyDay?
    @State private var showingSettings = false
    @State private var showingStreak = false
    @State private var showingPillars = false
    @State private var showingReadingChoice = false
    /// Text the loading cover is opening. Nil once the path has switched.
    @State private var readingTransition: ReadingText?
    @State private var readingTransitionID = 0
    @State private var showingGraceSheet = false
    @State private var startReadingAfterGrace = false
    /// Seeded from persisted progress so the path is already resting on today
    /// the first time it is laid out — no scroll happens at launch.
    @State private var pathScroll: PathScrollRequest
    /// What the path is actually drawing. Lags `completedDay` until the
    /// completion cover dismisses, so the checkmark and path can play then.
    @State private var displayedCompletedDay: Int
    @State private var ceremony: PathCeremony = .idle
    @State private var ceremonyToken = 0
    @State private var ceremonyGeneration = 0
    @State private var pathHaptic = PathHaptic()
    @State private var showingSections = false
    /// Live scroll position for the return arrow. The path does not read this,
    /// so tracking a drag does not rebuild the winding path.
    @StateObject private var scrollSample = JourneyScrollSample()
    /// Distance from the scroll view’s bottom edge to the screen bottom.
    /// The stair graphic uses this to sit in the strip under the tab bar.
    @State private var screenBottomGap: CGFloat?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(JourneyProgress.startDateKey) private var startTimestamp: Double = 0
    @AppStorage(JourneyProgress.completedDayKey) private var catechismCompletedDay = 0
    @AppStorage(BibleCourse.completedDayKey) private var bibleCompletedDay = 0
    @AppStorage(ReadingText.storageKey) private var readingTextRaw = ReadingText.catechism.rawValue
    @AppStorage(JourneyPartOrder.prayerFirstKey) private var startsWithChristianPrayer = false
    @AppStorage(ReadingStreak.completionDaysKey) private var completionDaysRaw = ""
    @AppStorage(ReadingStreak.gracePromptDayKey) private var gracePromptDay = ""

    /// Space above the winding path inside the scroll view.
    private static let pathTopPadding: CGFloat = 12

    /// How far below the visible top today’s node center rests. Leaves room
    /// for the breathing focus ring and a little parchment above it.
    private static let todayLead: CGFloat = 128

    /// Space between the stair graphic and the physical screen bottom. In the
    /// journey mock the stairs sit in the strip under the floating tab bar,
    /// with about this much parchment still showing beneath them.
    private static let stairScreenMargin: CGFloat = 18

    /// On iOS 26 the tab bar floats, leaving a strip along the screen bottom.
    /// The stair graphic drops into that strip. Earlier systems draw an opaque
    /// tab bar there, so the graphic stays on the scroll view’s bottom edge.
    private var stairFooterDrop: CGFloat {
        guard #available(iOS 26, *), let screenBottomGap else { return 0 }
        return screenBottomGap - Self.stairScreenMargin
    }

    private var stairFooterIsPlaced: Bool {
        if #available(iOS 26, *) { return screenBottomGap != nil }
        return true
    }

    private var stairSharesScrollBottom: Bool {
        if #available(iOS 26, *) { return false }
        return true
    }

    init() {
        let completed = Self.storedCompletedDay()
        _displayedCompletedDay = State(initialValue: completed)
        let offset = Self.restingOffset(completedDay: completed)
        _pathScroll = State(initialValue: PathScrollRequest(offset: offset))
    }

    private var readingText: ReadingText {
        ReadingText(rawValue: readingTextRaw) ?? .catechism
    }

    /// Frontier of whichever course the Reading sheet last chose.
    private var completedDay: Int {
        readingText == .bible ? bibleCompletedDay : catechismCompletedDay
    }

    private static func storedCompletedDay() -> Int {
        let stored = UserDefaults.standard.string(forKey: ReadingText.storageKey) ?? ""
        let text = ReadingText(rawValue: stored) ?? .catechism
        if text == .bible {
            return BibleCourse.completedDay()
        }
        return JourneyProgress.completedDay()
    }

    private var displayedStreak: Int {
        ReadingStreak.currentCount(stored: completionDaysRaw)
    }

    private var streakExtendedToday: Bool {
        ReadingStreak.snapshot(stored: completionDaysRaw).completedToday
    }

    /// Sittings for the course the Reading sheet last chose.
    private var activeCatalog: [CurriculumDay] {
        ReadingCourse.days(for: readingText)
    }

    /// Past week at the top, today in the middle, remaining section below.
    private var pathLook: JourneyPathLook {
        let catalog = activeCatalog
        switch ceremony {
        case .idle:
            JourneyPathLook.resting(completedDay: displayedCompletedDay, catalog: catalog)
        case .check(let finished):
            JourneyPathLook.sealing(finishedDay: finished, drawProgress: nil, catalog: catalog)
        case .draw(let finished, let progress):
            JourneyPathLook.sealing(finishedDay: finished, drawProgress: progress, catalog: catalog)
        case .awaken(let finished):
            JourneyPathLook.resting(
                completedDay: finished,
                awakeningDay: finished < catalog.count ? finished + 1 : nil,
                catalog: catalog
            )
        }
    }

    /// The day the section pill names. Stays on the sitting just finished
    /// while its checkmark and path play, then moves on with the scroll.
    private var featuredDay: JourneyDay? {
        switch ceremony {
        case .check(let finished), .draw(let finished, _):
            pathLook.days.first { $0.number == finished }
        case .idle, .awaken:
            pathLook.days.first(where: \.isCurrent) ?? pathLook.days.last(where: \.isCompleted)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                JourneyWindingPath(
                    look: pathLook,
                    selectedDayNumber: selectedLessonDay?.number,
                    onSelect: { day in
                        ColumnaSound.tap.play()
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
                .background(alignment: .top) {
                    JourneyScrollProbe(sample: scrollSample)
                        .frame(width: 1, height: 1)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                .legacyRestingOffset(pathScroll)
            }
            .modernRestingOffset(pathScroll)
            .scrollIndicators(.hidden)
            .softTopScrollEdge()
            .background(alignment: .bottom) {
                ScreenBottomGapReader { gap in
                    screenBottomGap = gap
                }
                .frame(width: 1, height: 1)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .overlay(alignment: .bottom) {
                JourneyStairFooter()
                    .offset(y: stairFooterDrop)
                    .opacity(stairFooterIsPlaced ? 1 : 0)
                    .animation(nil, value: screenBottomGap)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .overlay(alignment: .bottom) {
                ReturnToPlaceArrow(
                    sample: scrollSample,
                    nodeY: pathScroll.offset + Self.todayLead,
                    reduceMotion: reduceMotion
                ) {
                    ColumnaSound.tap.play()
                    scrollToCurrentLesson()
                }
                .padding(.bottom, stairSharesScrollBottom ? 8 + JourneyStairFooter.bandHeight : 8)
                .fixedSize()
            }
            .pinnedTopBar(spacing: 0) {
                Button {
                    ColumnaSound.tap.play()
                    showingSections = true
                } label: {
                    header
                }
                .buttonStyle(SectionPillButtonStyle(playsPressHaptic: true))
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity)
            }
            .onChange(of: startsWithChristianPrayer) {
                ceremonyGeneration += 1
                catechismCompletedDay = JourneyProgress.completedDay()
                displayedCompletedDay = completedDay
                ceremony = .idle
                selectedLessonDay = nil
                scrollToCurrentLesson()
            }
            .onChange(of: readingTextRaw) {
                ceremonyGeneration += 1
                displayedCompletedDay = completedDay
                ceremony = .idle
                selectedLessonDay = nil
                // The cover is still up. Jump so the new path is already
                // resting when the cover fades, instead of scrolling under it.
                scrollToCurrentLesson(animated: readingTransition == nil)
            }
            .navigationDestination(isPresented: $showingSections) {
                SectionsView(completedDay: catechismCompletedDay)
            }
            .onChange(of: showingSections) { _, showing in
                if !showing { noteCoverEnded() }
            }
            .onChange(of: showingPillars) { _, shown in
                if !shown { noteCoverEnded() }
            }
            .sensoryFeedback(trigger: pathHaptic) { _, cue in
                guard cue.token > 0 else { return nil }
                switch cue.kind {
                case .seal:
                    return .impact(weight: .medium, intensity: 0.55)
                case .step(let intensity):
                    return .impact(weight: .light, intensity: intensity)
                case .arrive:
                    return .impact(flexibility: .soft, intensity: 0.7)
                }
            }
            .task(id: ceremonyToken) {
                guard ceremonyToken > 0 else { return }
                await runCeremony()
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

                if #available(iOS 26, *) {
                    ToolbarSpacer(.fixed, placement: .topBarLeading)
                }

                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showingStreak = true
                    } label: {
                        HStack(spacing: 6) {
                            Text(Image(systemName: streakExtendedToday ? "flame.fill" : "exclamationmark.circle.fill"))
                                .foregroundStyle(streakExtendedToday ? AnyShapeStyle(ColumnaPalette.bronze) : AnyShapeStyle(.secondary))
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

                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showingReadingChoice = true
                    } label: {
                        Image(systemName: readingText.symbol)
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .padding(.trailing, -4)
                    .accessibilityLabel("Reading")
                    .accessibilityValue(readingText.title)
                    .accessibilityHint("Opens the choice between the Catechism and the Bible.")

                    Button {
                        showingPillars = true
                    } label: {
                        Image(systemName: ColumnaSymbol.pillars)
                    }
                    .padding(.leading, -4)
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
        .sheet(isPresented: $showingReadingChoice) {
            ReadingChoiceSheet { text in
                beginReadingTransition(to: text)
            }
        }
        .sheet(isPresented: $showingPillars) {
            PillarsView()
                .presentationDetents([.medium])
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
        .fullScreenCover(item: $presentedBible) { reading in
            BibleReaderView(reading: reading)
                .presentationBackground(ColumnaPalette.parchment)
        }
        .onAppear {
            if startTimestamp == 0 {
                JourneyProgress.markJourneyStartedIfNeeded()
                startTimestamp = JourneyProgress.startDate().timeIntervalSince1970
            }
            catechismCompletedDay = JourneyProgress.completedDay()
            bibleCompletedDay = BibleCourse.completedDay()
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
        .onChange(of: showingReadingChoice) { _, shown in
            if !shown { considerGracePrompt() }
        }
        .onChange(of: presentedLink) { _, link in
            if link == nil {
                noteCoverEnded()
                considerGracePrompt()
            }
        }
        .onChange(of: presentedBible) { _, reading in
            if reading == nil {
                noteCoverEnded()
                considerGracePrompt()
            }
        }
        .overlay {
            if let readingTransition {
                ReadingTransitionScreen(text: readingTransition, onFilled: commitReadingTransition)
                    .ignoresSafeArea()
                    .transition(.opacity)
            }
        }
        .onDisappear {
            guard ceremony != .idle else { return }
            ceremonyGeneration += 1
            displayedCompletedDay = completedDay
            ceremony = .idle
        }
    }

    /// Puts the cover up before the sheet finishes leaving. The stored text
    /// stays put until the loading bar has filled — rebuilding the path
    /// mid-bar stalls that animation.
    private func beginReadingTransition(to text: ReadingText) {
        readingTransitionID += 1
        readingTransition = text
    }

    /// The bar has reached the end. Swap the course under the cover, let the
    /// new path lay out, then lift the cover.
    private func commitReadingTransition() {
        guard let text = readingTransition else { return }
        let token = readingTransitionID
        Task { @MainActor in
            await Task.yield()
            guard token == readingTransitionID, readingTransition == text else { return }
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                readingTextRaw = text.rawValue
            }
            let settle = reduceMotion ? 280 : 220
            guard await pause(settle), token == readingTransitionID else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.32)) {
                readingTransition = nil
            }
            considerGracePrompt()
        }
    }

    private func startAvailableReading() {
        let days = JourneyDay.visiblePath(completedDay: completedDay, catalog: activeCatalog)
        guard let day = days.first(where: \.isCurrent) else { return }
        startReading(day)
    }

    private func startReading(_ day: JourneyDay) {
        selectedLessonDay = nil
        switch readingText {
        case .bible:
            presentedBible = BibleReading(dayNumber: day.number, title: day.title)
        case .catechism:
            presentedLink = CatechismLink(
                url: CatechismSource.url(forDay: day.number),
                title: day.title,
                dayNumber: day.number,
                canonicalDay: CatechismCatalog.day(day.number)?.canonicalDay
            )
        }
    }

    /// Once per local day, after a single missed sitting.
    private func considerGracePrompt() {
        guard presentedLink == nil, presentedBible == nil else { return }
        guard readingTransition == nil else { return }
        guard !showingSettings, !showingStreak, !showingPillars, !showingReadingChoice, !showingGraceSheet else { return }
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
        let catalog = ReadingCourse.days(for: ReadingCourse.storedText())
        let days = JourneyDay.visiblePath(completedDay: completedDay, catalog: catalog)
        let frontier = min(completedDay + 1, max(catalog.count, 1))
        guard let index = days.firstIndex(where: { $0.number == frontier }) else { return 0 }
        let centerY = pathTopPadding + JourneyWindingPath.nodeCenterY(index: index)
        return max(0, centerY - todayLead)
    }

    /// After a sitting is completed the path window shifts and the next day
    /// glides into place.
    private func scrollToCurrentLesson(animated: Bool = true) {
        let offset = Self.restingOffset(completedDay: displayedCompletedDay)
        pathScroll = PathScrollRequest(
            offset: offset,
            generation: pathScroll.generation + 1,
            animates: animated
        )
    }

    /// The journey path is uncovered again. If a sitting was finished while
    /// a reader, the sections list, or Pillars was up, play it now.
    private func noteCoverEnded() {
        guard presentedLink == nil, presentedBible == nil, !showingSections, !showingPillars else { return }
        guard completedDay > displayedCompletedDay else { return }
        ceremonyGeneration += 1
        ceremonyToken += 1
    }

    private func runCeremony() async {
        let generation = ceremonyGeneration
        let target = completedDay
        guard target > displayedCompletedDay else { return }

        func active() -> Bool {
            generation == ceremonyGeneration && !Task.isCancelled
        }

        if displayedCompletedDay < target - 1 {
            displayedCompletedDay = target - 1
        }

        guard await pause(340), active() else { return }

        if reduceMotion {
            displayedCompletedDay = target
            ceremony = .idle
            pulseHaptic(.seal)
            scrollToCurrentLesson()
            return
        }

        withAnimation(.spring(response: 0.52, dampingFraction: 0.64)) {
            ceremony = .check(finishedDay: target)
        }
        pulseHaptic(.seal)

        guard await pause(480), active() else { return }

        let catalog = activeCatalog
        let nextOnPath = target < catalog.count
            && JourneyDay.visiblePath(completedDay: target - 1, catalog: catalog).contains { $0.number == target + 1 }
        if nextOnPath {
            ceremony = .draw(finishedDay: target, progress: 0)
            guard await pause(40), active() else { return }
            ceremony = .draw(finishedDay: target, progress: 1)
            for (delay, intensity) in [(250, 0.32), (280, 0.46), (290, 0.6)] {
                guard await pause(delay), active() else { return }
                pulseHaptic(.step(intensity))
            }
            guard await pause(60), active() else { return }
        } else {
            guard await pause(280), active() else { return }
        }

        guard active() else { return }
        displayedCompletedDay = target
        withAnimation(.spring(response: 0.48, dampingFraction: 0.68)) {
            ceremony = .awaken(finishedDay: target)
        }
        pulseHaptic(.arrive)

        guard await pause(150), active() else { return }
        scrollToCurrentLesson()

        guard await pause(560), active() else { return }
        if active() {
            ceremony = .idle
        }
    }

    private func pulseHaptic(_ kind: PathHaptic.Kind) {
        pathHaptic = PathHaptic(token: pathHaptic.token + 1, kind: kind)
    }

    private func pause(_ milliseconds: Int) async -> Bool {
        do {
            try await Task.sleep(for: .milliseconds(milliseconds))
            return true
        } catch {
            return false
        }
    }

    private var streakAccessibility: String {
        let unit = displayedStreak == 1 ? "day" : "days"
        let today = streakExtendedToday ? "Extended today." : "Not extended today."
        return "\(displayedStreak) \(unit) streak. \(today) Opens streak details."
    }

    /// Duo-style unit banner — the rounded hill at the top of the path.
    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text((featuredDay?.part ?? "Journey").uppercased())
                    .font(.caption.weight(.bold))
                    .tracking(1.4)
                    .foregroundStyle(ColumnaPalette.onBronze.opacity(0.82))
                Text(featuredDay.map { "Day \($0.number) · \($0.sectionRangeLabel)" } ?? "Journey")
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
        guard let featuredDay else { return "Catechism sections" }
        return "\(featuredDay.part). Day \(featuredDay.number), \(featuredDay.sectionRangeLabel), \(featuredDay.title)."
    }
}

/// Repeating bronze stairs along the bottom of the journey scroll view.
/// Each motif is three hard-edged steps climbing to the right, matching the
/// pixel border under the journey tab.
private struct JourneyStairFooter: View {
    /// Height of the three stacked steps.
    static let bandHeight: CGFloat = 24

    var body: some View {
        Canvas { context, size in
            let stepW: CGFloat = 10
            let stepH: CGFloat = 8
            let gap: CGFloat = 14
            let motif = stepW * 3
            let pitch = motif + gap
            guard size.width > 1, pitch > 0 else { return }

            let count = max(1, Int(((size.width + gap) / pitch).rounded(.down)))
            let used = CGFloat(count) * pitch - gap
            var x = ((size.width - used) / 2).rounded()
            let y = (size.height - stepH * 3).rounded()
            let fill = GraphicsContext.Shading.color(ColumnaPalette.bronze)

            for _ in 0..<count {
                for level in 0..<3 {
                    let rect = CGRect(
                        x: x + CGFloat(level) * stepW,
                        y: y + CGFloat(2 - level) * stepH,
                        width: stepW,
                        height: stepH
                    )
                    context.fill(Path(rect), with: fill)
                }
                x += pitch
            }
        }
        .frame(height: Self.bandHeight)
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }
}

/// Reports how far this view’s bottom edge sits above the screen bottom.
private struct ScreenBottomGapReader: UIViewRepresentable {
    var onChange: (CGFloat) -> Void

    func makeUIView(context: Context) -> Probe {
        Probe()
    }

    func updateUIView(_ uiView: Probe, context: Context) {
        uiView.onChange = onChange
        uiView.report()
    }

    final class Probe: UIView {
        var onChange: ((CGFloat) -> Void)?
        private var lastGap: CGFloat = -1

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            backgroundColor = .clear
            isAccessibilityElement = false
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            // The stairs slide into the strip under the floating tab bar, past
            // this view’s container. Leave the scroll view itself clipped.
            if let container = superview, !(container is UIScrollView) {
                container.clipsToBounds = false
            }
            report()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            report()
        }

        func report() {
            guard let window else { return }
            let frame = convert(bounds, to: window)
            let gap = max(0, window.bounds.maxY - frame.maxY)
            guard abs(gap - lastGap) > 0.5 else { return }
            lastGap = gap
            let reportGap = gap
            DispatchQueue.main.async { [weak self] in
                self?.onChange?(reportGap)
            }
        }
    }
}

private struct JourneyWindingPath: View {
    let look: JourneyPathLook
    let selectedDayNumber: Int?

    private var days: [JourneyDay] { look.days }
    let onSelect: (JourneyDay) -> Void
    let onDismiss: () -> Void
    let onStart: (JourneyDay) -> Void

    /// Duo Math packs nodes tightly; keep this airier.
    static let spacing: CGFloat = 156
    private var spacing: CGFloat { Self.spacing }
    private let amplitude: CGFloat = 96
    private let calloutWidth: CGFloat = 252

    /// Days whose callout is still dismissing. Dropping z-order immediately
    /// lets the bubble slide under the next node while it fades.
    @State private var elevatedDays: Set<Int> = []
    @State private var elevationToken = 0
    @State private var pendingElevationRemoval: (day: Int, token: Int)?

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

                bronzePath(width: width, positions: positions)

                quoteLayer(positions: positions, width: width)

                if selectedDayNumber != nil {
                    Color.clear
                        .contentShape(Rectangle())
                        .frame(width: width, height: geo.size.height)
                        .onTapGesture(perform: onDismiss)
                        .accessibilityHidden(true)
                }

                ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                    let node = positions[index]
                    let placeBelow = shouldPlaceCalloutBelow(index: index, nodeY: node.y)
                    JourneyDayNode(
                        day: day,
                        playsSeal: look.sealingDay == day.number,
                        playsAwaken: look.awakeningDay == day.number
                    ) {
                        onSelect(day)
                    }
                    .overlay(alignment: placeBelow ? .top : .bottom) {
                        if day.number == selectedDayNumber {
                            anchoredCallout(
                                day: day,
                                node: node,
                                placeBelow: placeBelow,
                                width: width
                            )
                        }
                    }
                    // Keep the bubble’s scale transition in the node’s geometry.
                    // Without this, insertion inherits the path position and the
                    // bubble flies in from the top of the page.
                    .geometryGroup()
                    .position(node)
                    .zIndex(elevatedDays.contains(day.number) || day.number == selectedDayNumber ? 2 : 0)
                    .animation(nil, value: width)
                }
            }
            .onChange(of: selectedDayNumber) { oldValue, newValue in
                if let newValue {
                    elevatedDays.insert(newValue)
                }
                let removed = oldValue.flatMap { $0 == newValue ? nil : $0 }
                elevationToken += 1
                pendingElevationRemoval = removed.map { ($0, elevationToken) }
            }
            .task(id: elevationToken) {
                guard let pendingElevationRemoval else { return }
                try? await Task.sleep(for: .milliseconds(350))
                guard !Task.isCancelled else { return }
                if selectedDayNumber != pendingElevationRemoval.day {
                    elevatedDays.remove(pendingElevationRemoval.day)
                }
            }
        }
        .frame(height: pathHeight)
        .frame(maxWidth: .infinity)
    }

    private var pathHeight: CGFloat {
        // Room for today’s focus rings past the last node’s center.
        max(CGFloat(days.count) * spacing, 280) + 20
    }

    private static let progressStyle = StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round)

    @ViewBuilder
    private func bronzePath(width: CGFloat, positions: [CGPoint]) -> some View {
        let last = max(positions.count - 1, 0)
        let settled = min(max(look.fillIndex, 0), last)
        Group {
            if settled > 0, let start = positions.first {
                pathStroke(width: width, from: start.y, to: positions[settled].y)
                    .stroke(ColumnaPalette.bronze, style: Self.progressStyle)
            }
            if let target = look.drawingToIndex,
               positions.indices.contains(target),
               target > settled {
                pathStroke(width: width, from: positions[settled].y, to: positions[target].y)
                    .trim(from: 0, to: look.drawProgress)
                    .stroke(ColumnaPalette.bronze, style: Self.progressStyle)
                    .animation(.easeInOut(duration: 0.86), value: look.drawProgress)
            }
        }
        .allowsHitTesting(false)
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

    /// The bubble is an overlay of its node, not an offset from the top of the
    /// path. A spacer reserves the node’s height so the caret clears the day
    /// instead of the card sitting on top of it. Offset from the path origin
    /// animates from zero, which is what made the pop fly in from the top.
    @ViewBuilder
    private func anchoredCallout(day: JourneyDay, node: CGPoint, placeBelow: Bool, width: CGFloat) -> some View {
        let calloutX = clampedCalloutX(nodeX: node.x, width: width, calloutWidth: calloutWidth)
        let xShift = calloutX - node.x
        let drop = calloutFrameHeight(for: day) / 2 + calloutCenterClearance(for: day)
        let bubble = LessonStartCallout(
            day: day,
            caretOffset: -xShift,
            caretOnTop: placeBelow,
            onStart: { onStart(day) }
        )
        .frame(width: calloutWidth)

        VStack(spacing: 0) {
            if placeBelow {
                calloutSpacer(height: drop)
                bubble
            } else {
                bubble
                calloutSpacer(height: drop)
            }
        }
        .fixedSize()
        .transition(.scale(scale: 0.86, anchor: placeBelow ? .top : .bottom).combined(with: .opacity))
        .alignmentGuide(HorizontalAlignment.center) { dimensions in
            dimensions[HorizontalAlignment.center] - xShift
        }
    }

    private func calloutSpacer(height: CGFloat) -> some View {
        Color.clear
            .frame(width: calloutWidth, height: height)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }

    /// Layout height of the node, including the lip above and below the face.
    private func calloutFrameHeight(for day: JourneyDay) -> CGFloat {
        let diameter: CGFloat = (day.isCurrent || (day.isCompleted && day.isOnCurriculum)) ? 88 : 80
        return diameter + JourneyDayNode.lipDepth * 2
    }

    /// Distance from the face center to the near edge of the bubble.
    private func calloutCenterClearance(for day: JourneyDay) -> CGFloat {
        let radius: CGFloat = day.isCurrent ? 61 : 40 + JourneyDayNode.lipDepth
        return radius + 10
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
}

/// Circle face sitting on a darker lip, the same press as `ColumnaPrimaryButtonStyle`.
private struct JourneyDayButtonStyle: ButtonStyle {
    var lip: Color
    var diameter: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(
                JourneyDayLip(
                    lip: lip,
                    diameter: diameter,
                    pressed: configuration.isPressed
                )
            )
            .sensoryFeedback(trigger: configuration.isPressed) { _, pressed in
                pressed ? .selection : nil
            }
    }
}

private struct JourneyDayLip: ViewModifier {
    var lip: Color
    var diameter: CGFloat
    var pressed: Bool

    func body(content: Content) -> some View {
        let depth = JourneyDayNode.lipDepth
        ZStack(alignment: .top) {
            Circle()
                .fill(lip)
                .frame(width: diameter, height: diameter)
                .padding(.top, depth * 2)

            content
                .padding(.top, depth)
                .offset(y: pressed ? depth : 0)
        }
        .frame(width: diameter, height: diameter + depth * 2, alignment: .top)
        .animation(.easeOut(duration: 0.08), value: pressed)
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
    var playsSeal = false
    var playsAwaken = false
    let action: () -> Void

    /// How far the face sits above its darker lip. Same construction as the
    /// onboarding Continue button, a little deeper so it reads on a circle.
    static let lipDepth: CGFloat = 6

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sealRipple = false
    @State private var wakeScale: CGFloat = 1

    var body: some View {
        Group {
            if day.isInteractive {
                Button(action: action) { node }
                    .buttonStyle(JourneyDayButtonStyle(lip: lip, diameter: glyphDiameter))
            } else {
                node
                    .modifier(JourneyDayLip(lip: lip, diameter: glyphDiameter, pressed: false))
                    .allowsHitTesting(false)
            }
        }
        .scaleEffect(wakeScale)
        .animation(reduceMotion ? nil : .spring(response: 0.48, dampingFraction: 0.72), value: isAccented)
        .overlay { sealRippleRing }
        .onChange(of: playsSeal) { _, play in
            guard play, !reduceMotion else {
                sealRipple = false
                return
            }
            sealRipple = false
            withAnimation(.easeOut(duration: 0.72)) {
                sealRipple = true
            }
        }
        .onChange(of: playsAwaken) { _, play in
            guard play, !reduceMotion else { return }
            wakeScale = 1.06
            Task { @MainActor in
                withAnimation(.spring(response: 0.46, dampingFraction: 0.58)) {
                    wakeScale = 1
                }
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

            if showsCompletionCheck {
                Image(systemName: "checkmark")
                    .font(.system(size: isAccented ? 34 : 28, weight: .bold, design: .rounded))
                    .foregroundStyle(glyphColor)
                    .symbolEffect(.bounce, value: playsSeal)
                    .transition(sealTransition)
                    .accessibilityHidden(true)
            } else {
                Text("\(day.number)")
                    .font(.system(size: isAccented ? 34 : 28, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(glyphColor)
                    .transition(.scale(scale: 0.72).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.64), value: showsCompletionCheck)
        .animation(reduceMotion ? nil : .spring(response: 0.48, dampingFraction: 0.72), value: day.isCurrent)
        .overlay {
            if day.isCurrent {
                currentFocusRing
                    .offset(y: focusRingOffset)
                    .transition(.opacity)
            }
        }
    }

    private var sealTransition: AnyTransition {
        .modifier(
            active: SealGlyphMotion(progress: 1),
            identity: SealGlyphMotion(progress: 0)
        )
    }

    @ViewBuilder
    private var sealRippleRing: some View {
        if playsSeal || sealRipple {
            Circle()
                .stroke(ColumnaPalette.bronze.opacity(0.55), lineWidth: 3)
                .frame(width: 96, height: 96)
                .scaleEffect(sealRipple ? 1.62 : 0.84)
                .opacity(sealRipple ? 0 : 0.75)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// The lip hangs below the face, so a ring centered on the face sits high
    /// of the button. Half the lip depth centers it on the face and its shadow.
    private var focusRingOffset: CGFloat { Self.lipDepth / 2 }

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

    private var lip: Color {
        if isAccented { return ColumnaPalette.bronzeEdge }
        return ColumnaPalette.stoneEdge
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

/// How far the journey path has drawn the latest completion.
private enum PathCeremony: Equatable {
    case idle
    case check(finishedDay: Int)
    case draw(finishedDay: Int, progress: CGFloat)
    case awaken(finishedDay: Int)
}

private struct PathHaptic: Equatable {
    enum Kind: Equatable {
        case seal
        case step(Double)
        case arrive
    }

    var token = 0
    var kind: Kind = .arrive
}

private struct JourneyPathLook {
    var days: [JourneyDay]
    /// Node index the settled bronze stroke reaches, inclusive.
    var fillIndex: Int
    /// While set, bronze trim grows from `fillIndex` to this index.
    var drawingToIndex: Int?
    var drawProgress: CGFloat
    var sealingDay: Int?
    var awakeningDay: Int?

    static func resting(
        completedDay: Int,
        awakeningDay: Int? = nil,
        catalog: [CurriculumDay] = CatechismCatalog.days
    ) -> JourneyPathLook {
        let days = JourneyDay.visiblePath(completedDay: completedDay, catalog: catalog)
        let fill = days.firstIndex(where: \.isCurrent)
            ?? days.lastIndex(where: \.isCompleted)
            ?? 0
        return JourneyPathLook(
            days: days,
            fillIndex: fill,
            drawingToIndex: nil,
            drawProgress: 1,
            sealingDay: nil,
            awakeningDay: awakeningDay
        )
    }

    /// The sitting that just finished shows its check. The next day stays
    /// unlit until the path between them has drawn.
    static func sealing(
        finishedDay: Int,
        drawProgress: CGFloat?,
        catalog: [CurriculumDay] = CatechismCatalog.days
    ) -> JourneyPathLook {
        let base = JourneyDay.visiblePath(completedDay: max(finishedDay - 1, 0), catalog: catalog)
        let days = base.map { day in
            day.number == finishedDay
                ? day.presented(isCompleted: true, isCurrent: false)
                : day
        }
        let fill = days.firstIndex { $0.number == finishedDay } ?? 0
        let nextIndex = days.firstIndex { $0.number == finishedDay + 1 }
        return JourneyPathLook(
            days: days,
            fillIndex: fill,
            drawingToIndex: drawProgress == nil ? nil : nextIndex,
            drawProgress: drawProgress ?? 0,
            sealingDay: finishedDay,
            awakeningDay: nil
        )
    }
}

/// Where the journey scroll view currently sits, in the path’s layout space.
/// Updated from UIKit so a drag does not invalidate the path.
private final class JourneyScrollSample: ObservableObject {
    @Published private(set) var offsetY: CGFloat = 0
    @Published private(set) var viewportHeight: CGFloat = 0
    /// Set once the person actually drags the path, so the opening glide and
    /// the completion scroll do not flash the return arrow.
    @Published private(set) var userHasScrolled = false

    func update(offsetY: CGFloat, viewportHeight: CGFloat) {
        guard viewportHeight > 1 else { return }
        let offsetChanged = abs(self.offsetY - offsetY) > 0.5
        let viewportChanged = abs(self.viewportHeight - viewportHeight) > 0.5
        guard offsetChanged || viewportChanged || self.viewportHeight == 0 else { return }
        self.offsetY = offsetY
        self.viewportHeight = viewportHeight
    }

    func markUserScrolled() {
        guard !userHasScrolled else { return }
        userHasScrolled = true
    }
}

/// Sits at the top of the journey scroll content and reports how far that
/// point has moved above the scroll view. The same space `restingOffset` uses.
private struct JourneyScrollProbe: UIViewRepresentable {
    var sample: JourneyScrollSample

    func makeUIView(context: Context) -> Probe {
        let view = Probe()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.isAccessibilityElement = false
        view.sample = sample
        return view
    }

    func updateUIView(_ uiView: Probe, context: Context) {
        uiView.sample = sample
    }

    static func dismantleUIView(_ uiView: Probe, coordinator: ()) {
        uiView.detach()
    }

    final class Probe: UIView {
        var sample: JourneyScrollSample?
        private var offsetObservation: NSKeyValueObservation?
        private var boundsObservation: NSKeyValueObservation?
        private var dragObservation: NSKeyValueObservation?
        private var trackObservation: NSKeyValueObservation?
        private var decelerateObservation: NSKeyValueObservation?
        private weak var observedScrollView: UIScrollView?
        private var reportScheduled = false

        override func didMoveToSuperview() {
            super.didMoveToSuperview()
            attachIfNeeded()
            scheduleReport()
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window == nil {
                detach()
            } else {
                attachIfNeeded()
                scheduleReport()
            }
        }

        func detach() {
            offsetObservation = nil
            boundsObservation = nil
            dragObservation = nil
            trackObservation = nil
            decelerateObservation = nil
            observedScrollView = nil
        }

        private func attachIfNeeded() {
            guard let scrollView = enclosingScrollView else { return }
            guard observedScrollView !== scrollView else { return }
            detach()
            observedScrollView = scrollView
            offsetObservation = scrollView.observe(\.contentOffset, options: [.new]) { [weak self] _, _ in
                self?.scheduleReport()
            }
            boundsObservation = scrollView.observe(\.bounds, options: [.new]) { [weak self] _, _ in
                self?.scheduleReport()
            }
            dragObservation = scrollView.observe(\.isDragging, options: [.new]) { [weak self] scrollView, _ in
                self?.noteInteraction(scrollView)
            }
            trackObservation = scrollView.observe(\.isTracking, options: [.new]) { [weak self] scrollView, _ in
                self?.noteInteraction(scrollView)
            }
            decelerateObservation = scrollView.observe(\.isDecelerating, options: [.new]) { [weak self] scrollView, _ in
                self?.noteInteraction(scrollView)
            }
            scheduleReport()
        }

        private func noteInteraction(_ scrollView: UIScrollView) {
            guard scrollView.isTracking || scrollView.isDragging || scrollView.isDecelerating else { return }
            DispatchQueue.main.async { [weak self] in
                self?.sample?.markUserScrolled()
            }
        }

        /// Wait until the content view has been positioned for this offset.
        private func scheduleReport() {
            guard !reportScheduled else { return }
            reportScheduled = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.reportScheduled = false
                self.report()
            }
        }

        private func report() {
            attachIfNeeded()
            guard let scrollView = observedScrollView ?? enclosingScrollView else { return }
            guard scrollView.bounds.height > 1 else { return }
            let frame = convert(bounds, to: scrollView)
            sample?.update(offsetY: -frame.minY, viewportHeight: scrollView.bounds.height)
        }

        private var enclosingScrollView: UIScrollView? {
            var view = superview
            while let current = view {
                if let scrollView = current as? UIScrollView { return scrollView }
                view = current.superview
            }
            return nil
        }
    }
}

/// Small arrow just above the tab bar. Appears once the current sitting has
/// left the screen, and scrolls back to it.
private struct ReturnToPlaceArrow: View {
    @ObservedObject var sample: JourneyScrollSample
    var nodeY: CGFloat
    var reduceMotion: Bool
    var onReturn: () -> Void

    @State private var shown = false
    @State private var pointsUp = true
    /// Launch applies the resting offset after the first layout sample.
    /// Ignore that jump so the arrow does not flash on the way to today.
    @State private var hasSeenHome = false

    var body: some View {
        ZStack {
            if shown {
                Button(action: onReturn) {
                    Image(systemName: pointsUp ? "arrow.up" : "arrow.down")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(ColumnaPalette.onBronze)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 36, height: 36)
                        .background {
                            Circle()
                                .fill(ColumnaPalette.bronzeDeep)
                                .shadow(color: Color.black.opacity(0.18), radius: 8, y: 3)
                        }
                        .overlay {
                            Circle()
                                .strokeBorder(ColumnaPalette.bronzeEdge, lineWidth: 1.25)
                        }
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(ColumnaTapHapticStyle())
                .accessibilityLabel("Back to your place")
                .accessibilityHint(pointsUp
                    ? "Scrolls up to the current sitting."
                    : "Scrolls down to the current sitting.")
                .transition(.scale(scale: 0.82).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: shown)
        .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: pointsUp)
        .allowsHitTesting(shown)
        .onChange(of: sample.offsetY) { _, _ in refresh() }
        .onChange(of: sample.viewportHeight) { _, _ in refresh() }
        .onChange(of: sample.userHasScrolled) { _, _ in refresh() }
        .onChange(of: nodeY) { _, _ in refresh() }
        .onAppear(perform: refresh)
    }

    /// Center of the current sitting, compared with the visible scroll view.
    /// A dead zone keeps the arrow from flickering as the node crosses an edge.
    private func refresh() {
        let viewport = sample.viewportHeight
        guard viewport > 1 else { return }
        let top = sample.offsetY
        let bottom = top + viewport
        let outside: CGFloat = 16
        let inside: CGFloat = 56
        let above = nodeY < top - outside
        let below = nodeY > bottom + outside
        let centerOnScreen = nodeY >= top && nodeY <= bottom
        let comfortablyHome = nodeY > top + inside && nodeY < bottom - inside

        if centerOnScreen {
            hasSeenHome = true
        }
        guard hasSeenHome, sample.userHasScrolled else {
            shown = false
            return
        }
        if above || below {
            pointsUp = above
            shown = true
        } else if comfortablyHome {
            shown = false
        }
    }
}

/// Checkmark entrance: a small turn and rise, then it settles.
private struct SealGlyphMotion: ViewModifier, Animatable {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content
            .scaleEffect(0.4 + 0.6 * (1 - progress))
            .rotationEffect(.degrees(-16 * progress))
            .opacity(1 - progress)
    }
}
