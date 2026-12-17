import Combine
import SwiftData
import SwiftUI

private struct ReadingLaunchBlockers: OptionSet {
    let rawValue: Int

    static let settings = ReadingLaunchBlockers(rawValue: 1 << 0)
    static let streak = ReadingLaunchBlockers(rawValue: 1 << 1)
    static let pillars = ReadingLaunchBlockers(rawValue: 1 << 2)
    static let readingChoice = ReadingLaunchBlockers(rawValue: 1 << 3)
    static let grace = ReadingLaunchBlockers(rawValue: 1 << 4)
    static let sections = ReadingLaunchBlockers(rawValue: 1 << 5)
    static let catechism = ReadingLaunchBlockers(rawValue: 1 << 6)
    static let bible = ReadingLaunchBlockers(rawValue: 1 << 7)
    static let whatsNew = ReadingLaunchBlockers(rawValue: 1 << 8)
}

struct JourneyView: View {
    var readingLaunchID: Int

    @State private var presentedLink: CatechismLink?
    @State private var presentedBible: BibleReading?
    @State private var selectedLessonDay: JourneyDay?
    @State private var showingSettings = false
    @State private var showingStreak = false
    @State private var showingPillars = false
    @State private var showingReadingChoice = false
    @State private var readingTransition: ReadingText?
    @State private var readingTransitionID = 0
    @State private var showingGraceSheet = false
    @State private var showingWhatsNew = false
    @State private var showingReadingSwitchTip = false
    @State private var pendingReadingSwitchTip = false
    @State private var switchToBibleAfterWhatsNew = false
    @State private var switchToBibleAfterSettings = false
    @State private var startReadingAfterGrace = false
    @State private var startReadingAfterStreak = false
    @State private var isOpeningFromNotification = false
    @State private var launchBlockers: ReadingLaunchBlockers = []
    @State private var handledReadingLaunchID = 0
    @State private var pathScroll: PathScrollRequest
    @State private var displayedCompletedDay: Int
    @State private var ceremony: PathCeremony = .idle
    @State private var ceremonyToken = 0
    @State private var ceremonyGeneration = 0
    @State private var pathHaptic = PathHaptic()
    @State private var showingSections = false
    @State private var verticalBarEdge: HorizontalEdge?
    @State private var verticalReadingButtonFrame: CGRect = .zero

    private var verticalToolbar: Bool {
        verticalBarEdge != nil
    }
    @StateObject private var scrollSample = JourneyScrollSample()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(JourneyProgress.startDateKey) private var startTimestamp: Double = 0
    @AppStorage(JourneyProgress.completedDayKey) private var catechismCompletedDay = 0
    @AppStorage(BibleCourse.completedDayKey) private var bibleCompletedDay = 0
    @AppStorage(BibleChaptersPerDay.storageKey) private var bibleChaptersPerDay = BibleChaptersPerDay.defaultValue
    @AppStorage(ReadingText.storageKey) private var readingTextRaw = ReadingText.catechism.rawValue
    @AppStorage(JourneyPartOrder.prayerFirstKey) private var startsWithChristianPrayer = false
    @AppStorage(ReadingStreak.completionDaysKey) private var completionDaysRaw = ""
    @AppStorage(ReadingStreak.gracePromptDayKey) private var gracePromptDay = ""
    @AppStorage(ReadingStreak.welcomeBackPromptDayKey) private var welcomeBackPromptDay = ""

    private static let pathTopPadding: CGFloat = 12

    private static let todayLead: CGFloat = 128

    init(readingLaunchID: Int = 0) {
        self.readingLaunchID = readingLaunchID
        let completed = Self.storedCompletedDay()
        _displayedCompletedDay = State(initialValue: completed)
        let offset = Self.restingOffset(completedDay: completed)
        _pathScroll = State(initialValue: PathScrollRequest(offset: offset))
    }

    private var readingText: ReadingText {
        ReadingText(rawValue: readingTextRaw) ?? .catechism
    }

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

    private var activeCatalog: [CurriculumDay] {
        ReadingCourse.days(for: readingText)
    }

    private var pathLook: JourneyPathLook {
        let catalog = activeCatalog
        switch ceremony {
        case .idle:
            return JourneyPathLook.resting(completedDay: displayedCompletedDay, catalog: catalog)
        case .check(let finished):
            return JourneyPathLook.sealing(finishedDay: finished, drawProgress: nil, catalog: catalog)
        case .draw(let finished, let progress):
            return JourneyPathLook.sealing(finishedDay: finished, drawProgress: progress, catalog: catalog)
        case .awaken(let finished):
            return JourneyPathLook.resting(
                completedDay: finished,
                awakeningDay: finished < catalog.count ? finished + 1 : nil,
                catalog: catalog
            )
        }
    }

    private var featuredDay: JourneyDay? {
        switch ceremony {
        case .check(let finished), .draw(let finished, _):
            pathLook.days.first { $0.number == finished }
        case .idle, .awaken:
            pathLook.days.first(where: \.isCurrent) ?? pathLook.days.last(where: \.isCompleted)
        }
    }

    /// The journey shows one Catechism part at a time. Bible readings keep Bethlehem.
    private var footerScene: JourneyPixelScene {
        guard readingText == .catechism, let part = pathLook.days.first?.part else {
            return .bethlehem
        }
        return JourneyPixelScene.forPart(part)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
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
                    .background(alignment: .top) {
                        JourneyScrollProbe(sample: scrollSample)
                            .frame(width: 1, height: 1)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }

                    JourneySceneFooter(scene: footerScene)
                }
                .legacyRestingOffset(pathScroll)
            }
            .modernRestingOffset(pathScroll)
            .scrollIndicators(.hidden)
            .softTopScrollEdge()
            .overlay(alignment: .bottom) {
                ReturnToPlaceArrow(
                    sample: scrollSample,
                    nodeY: pathScroll.offset + Self.todayLead,
                    reduceMotion: reduceMotion
                ) {
                    ColumnaSound.tap.play()
                    scrollToCurrentLesson()
                }
                .padding(.bottom, 8)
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
                scrollToCurrentLesson(animated: readingTransition == nil)
                Task { await DailyReadingNotification.schedule() }
            }
            .navigationDestination(isPresented: $showingSections) {
                SectionsView(completedDay: completedDay, readingText: readingText)
            }
            .onChange(of: showingSections) { _, showing in
                if !showing {
                    noteCoverEnded()
                    clearedLaunchBlocker(.sections)
                }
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
            .background {
                JourneyVerticalBarProbe(edge: $verticalBarEdge)
            }
            .overlay {
                if let verticalBarEdge {
                    VerticalBarPopoverAnchor(
                        isPresented: $showingReadingSwitchTip,
                        edge: verticalBarEdge,
                        buttonGlobalFrame: verticalReadingButtonFrame
                    )
                }
            }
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
                    if verticalToolbar {
                        Button {
                            showingReadingSwitchTip = false
                            showingReadingChoice = true
                        } label: {
                            Image(systemName: readingText.symbol)
                                .font(.body)
                                .contentTransition(.symbolEffect(.replace))
                                .frame(height: 24)
                                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] }
                                .background {
                                    GeometryReader { proxy in
                                        Color.clear
                                            .onAppear {
                                                verticalReadingButtonFrame = proxy.frame(in: .global)
                                            }
                                            .onChange(of: proxy.frame(in: .global)) { _, frame in
                                                verticalReadingButtonFrame = frame
                                            }
                                    }
                                }
                        }
                        .accessibilityLabel("Reading")
                        .accessibilityValue(readingText.title)
                        .accessibilityHint("Opens the choice between the Catechism and the Bible.")

                        Button {
                            showingPillars = true
                        } label: {
                            Image(systemName: ColumnaSymbol.pillars)
                                .font(.body)
                                .frame(height: 24)
                                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] }
                        }
                        .accessibilityLabel("Pillars")
                        .accessibilityHint("Opens the four parts of the Catechism.")
                    } else {
                        Button {
                            showingReadingSwitchTip = false
                            showingReadingChoice = true
                        } label: {
                            Image(systemName: readingText.symbol)
                                .contentTransition(.symbolEffect(.replace))
                        }
                        .padding(.trailing, -4)
                        .accessibilityLabel("Reading")
                        .accessibilityValue(readingText.title)
                        .accessibilityHint("Opens the choice between the Catechism and the Bible.")
                        .popover(
                            isPresented: $showingReadingSwitchTip,
                            attachmentAnchor: .rect(.bounds),
                            arrowEdge: .top
                        ) {
                            ReadingSwitchTipPopover {
                                showingReadingSwitchTip = false
                            }
                        }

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
        }
        .sheet(isPresented: $showingSettings, onDismiss: {
            if switchToBibleAfterSettings {
                switchToBibleAfterSettings = false
                if readingText != .bible {
                    beginReadingTransition(to: .bible)
                }
            }
            clearedLaunchBlocker(.settings)
        }) {
            SettingsView(onSwitchToBible: {
                switchToBibleAfterSettings = true
            })
        }
        .sheet(isPresented: $showingWhatsNew, onDismiss: {
            if switchToBibleAfterWhatsNew {
                switchToBibleAfterWhatsNew = false
                if readingText != .bible {
                    beginReadingTransition(to: .bible)
                }
            }
            if WhatsNewAnnouncement.shouldPresentSwitchTip() {
                pendingReadingSwitchTip = true
            }
            clearedLaunchBlocker(.whatsNew)
            considerReadingSwitchTip()
            considerStreakPrompt()
        }) {
            WhatsNewSheet {
                if readingText != .bible {
                    switchToBibleAfterWhatsNew = true
                }
            }
        }
        .sheet(isPresented: $showingStreak, onDismiss: {
            if startReadingAfterStreak {
                startReadingAfterStreak = false
                startAvailableReading()
            }
            clearedLaunchBlocker(.streak)
        }) {
            StreakSheet(onStartToday: {
                startReadingAfterStreak = true
                showingStreak = false
            })
        }
        .sheet(isPresented: $showingReadingChoice, onDismiss: { clearedLaunchBlocker(.readingChoice) }) {
            ReadingChoiceSheet { text in
                beginReadingTransition(to: text)
            }
        }
        .sheet(isPresented: $showingPillars, onDismiss: { clearedLaunchBlocker(.pillars) }) {
            PillarsView()
                .columnaSheetDetents([.medium])
                .presentationBackground(ColumnaPalette.parchment)
        }
        .sheet(isPresented: $showingGraceSheet, onDismiss: {
            if startReadingAfterGrace {
                startReadingAfterGrace = false
                startAvailableReading()
            }
            clearedLaunchBlocker(.grace)
        }) {
            StreakGraceSheet(streak: displayedStreak) {
                startReadingAfterGrace = true
                showingGraceSheet = false
            }
        }
        .fullScreenCover(item: $presentedLink, onDismiss: { clearedLaunchBlocker(.catechism) }) { link in
            CatechismReaderView(
                url: link.url,
                readingTitle: link.title,
                dayNumber: link.dayNumber,
                canonicalDay: link.canonicalDay
            )
                .presentationBackground(ColumnaPalette.vaticanField)
        }
        .fullScreenCover(item: $presentedBible, onDismiss: { clearedLaunchBlocker(.bible) }) { reading in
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
            consumeReadingLaunch()
            considerWhatsNewPrompt()
            considerStreakPrompt()
        }
        .onChange(of: bibleChaptersPerDay) { _, _ in
            BibleCourse.syncCompletedDayWithCurrentPlan()
            bibleCompletedDay = BibleCourse.completedDay()
            displayedCompletedDay = completedDay
            WidgetSync.sync()
        }
        .onChange(of: readingTextRaw) { _, _ in
            WidgetSync.sync()
        }
        .onChange(of: startsWithChristianPrayer) { _, _ in
            WidgetSync.sync()
        }
        .onChange(of: readingLaunchID) { _, _ in
            consumeReadingLaunch()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                considerStreakPrompt()
            }
        }
        .onChange(of: showingSettings) { _, shown in
            if !shown { considerStreakPrompt() }
        }
        .onChange(of: showingStreak) { _, shown in
            if !shown { considerStreakPrompt() }
        }
        .onChange(of: showingPillars) { _, shown in
            if !shown { considerStreakPrompt() }
        }
        .onChange(of: showingReadingChoice) { _, shown in
            if !shown { considerStreakPrompt() }
        }
        .onChange(of: showingReadingSwitchTip) { _, shown in
            if !shown { considerStreakPrompt() }
        }
        .onChange(of: presentedLink) { _, link in
            if link == nil {
                noteCoverEnded()
                considerStreakPrompt()
            }
        }
        .onChange(of: presentedBible) { _, reading in
            if reading == nil {
                noteCoverEnded()
                considerStreakPrompt()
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

    private func beginReadingTransition(to text: ReadingText) {
        readingTransitionID += 1
        readingTransition = text
    }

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
            considerReadingSwitchTip()
            considerStreakPrompt()
        }
    }

    private func startAvailableReading() {
        let days = JourneyDay.visiblePath(completedDay: completedDay, catalog: activeCatalog)
        guard let day = days.first(where: \.isCurrent) else { return }
        startReading(day)
    }

    private func consumeReadingLaunch() {
        guard readingLaunchID != 0, readingLaunchID != handledReadingLaunchID else { return }
        handledReadingLaunchID = readingLaunchID
        openReadingFromNotification()
    }

    /// Dismiss anything covering the journey, then open the next sitting once
    /// those presentations have finished leaving the screen.
    private func openReadingFromNotification() {
        var blockers = ReadingLaunchBlockers()
        if showingSettings { blockers.insert(.settings) }
        if showingStreak { blockers.insert(.streak) }
        if showingPillars { blockers.insert(.pillars) }
        if showingReadingChoice { blockers.insert(.readingChoice) }
        if showingGraceSheet { blockers.insert(.grace) }
        if showingWhatsNew { blockers.insert(.whatsNew) }
        if showingSections { blockers.insert(.sections) }
        if presentedLink != nil { blockers.insert(.catechism) }
        if presentedBible != nil { blockers.insert(.bible) }
        isOpeningFromNotification = true
        launchBlockers = blockers
        showingSettings = false
        showingStreak = false
        showingPillars = false
        showingReadingChoice = false
        showingGraceSheet = false
        showingWhatsNew = false
        showingReadingSwitchTip = false
        pendingReadingSwitchTip = false
        showingSections = false
        readingTransition = nil
        presentedLink = nil
        presentedBible = nil
        let delay: Duration = blockers.isEmpty ? .milliseconds(80) : .milliseconds(650)
        Task { @MainActor in
            try? await Task.sleep(for: delay)
            finishNotificationLaunch()
        }
    }

    private func clearedLaunchBlocker(_ blocker: ReadingLaunchBlockers) {
        guard isOpeningFromNotification else { return }
        launchBlockers.remove(blocker)
        guard launchBlockers.isEmpty else { return }
        finishNotificationLaunch()
    }

    private func finishNotificationLaunch() {
        guard isOpeningFromNotification else { return }
        isOpeningFromNotification = false
        launchBlockers = []
        startAvailableReading()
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

    private func considerWhatsNewPrompt() {
        guard !isOpeningFromNotification else { return }
        guard presentedLink == nil, presentedBible == nil else { return }
        guard readingTransition == nil else { return }
        guard !showingSettings, !showingStreak, !showingPillars, !showingReadingChoice, !showingGraceSheet, !showingWhatsNew, !showingSections else { return }
        guard WhatsNewAnnouncement.shouldAutoPresentWhatsNew() else { return }
        WhatsNewAnnouncement.markWhatsNewSeen()
        showingWhatsNew = true
    }

    private func considerReadingSwitchTip() {
        guard pendingReadingSwitchTip, WhatsNewAnnouncement.shouldPresentSwitchTip() else { return }
        guard !isOpeningFromNotification else { return }
        guard presentedLink == nil, presentedBible == nil else { return }
        guard readingTransition == nil else { return }
        guard !showingSettings, !showingStreak, !showingPillars, !showingReadingChoice, !showingGraceSheet, !showingWhatsNew, !showingReadingSwitchTip, !showingSections else { return }
        pendingReadingSwitchTip = false
        WhatsNewAnnouncement.markSwitchTipSeen()
        let delay = reduceMotion ? 120 : 350
        Task { @MainActor in
            guard await pause(delay) else { return }
            guard !isOpeningFromNotification, presentedLink == nil, presentedBible == nil, readingTransition == nil else { return }
            guard !showingSettings, !showingStreak, !showingPillars, !showingReadingChoice, !showingGraceSheet, !showingWhatsNew, !showingSections else { return }
            showingReadingSwitchTip = true
        }
    }

    private func considerStreakPrompt() {
        guard !isOpeningFromNotification else { return }
        guard presentedLink == nil, presentedBible == nil else { return }
        guard readingTransition == nil else { return }
        guard !showingSettings, !showingStreak, !showingPillars, !showingReadingChoice, !showingGraceSheet, !showingWhatsNew, !showingReadingSwitchTip, !pendingReadingSwitchTip, !showingSections else { return }
        let snapshot = ReadingStreak.snapshot(stored: completionDaysRaw)
        let todayKey = ReadingStreak.dayKey(for: .now)
        if snapshot.isInGracePeriod {
            guard gracePromptDay != todayKey else { return }
            gracePromptDay = todayKey
            showingGraceSheet = true
        } else if snapshot.isReturningAfterBreak {
            guard welcomeBackPromptDay != todayKey else { return }
            welcomeBackPromptDay = todayKey
            showingStreak = true
        }
    }

    private static func restingOffset(completedDay: Int) -> CGFloat {
        let catalog = ReadingCourse.days(for: ReadingCourse.storedText())
        let days = JourneyDay.visiblePath(completedDay: completedDay, catalog: catalog)
        let frontier = min(completedDay + 1, max(catalog.count, 1))
        guard let index = days.firstIndex(where: { $0.number == frontier }) else { return 0 }
        let centerY = pathTopPadding + JourneyWindingPath.nodeCenterY(index: index)
        return max(0, centerY - todayLead)
    }

    private func scrollToCurrentLesson(animated: Bool = true) {
        let offset = Self.restingOffset(completedDay: displayedCompletedDay)
        pathScroll = PathScrollRequest(
            offset: offset,
            generation: pathScroll.generation + 1,
            animates: animated
        )
    }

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
        let today = streakExtendedToday ? "Extended today." : "Not extended today."
        return "\(displayedStreak) day streak. \(today) Opens your progress."
    }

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
        .accessibilityHint(
            readingText == .bible
                ? "Opens the Bible books and chapters list."
                : "Opens the Catechism sections list."
        )
        .accessibilityAddTraits(.isButton)
    }

    private var headerAccessibility: String {
        guard let featuredDay else {
            return readingText == .bible ? "Bible books" : "Catechism sections"
        }
        return "\(featuredDay.part). Day \(featuredDay.number), \(featuredDay.sectionRangeLabel), \(featuredDay.title)."
    }
}

private struct JourneyVerticalBarProbe: View {
    @Binding var edge: HorizontalEdge?

    var body: some View {
        if #available(iOS 27.1, *) {
            JourneyVerticalBarObserver(edge: $edge)
        }
    }
}

@available(iOS 27.1, *)
private struct JourneyVerticalBarObserver: View {
    @Environment(\.toolbarVerticalEdge) private var toolbarVerticalEdge
    @Binding var edge: HorizontalEdge?

    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onChange(of: toolbarVerticalEdge, initial: true) { _, newEdge in
                guard edge != newEdge else { return }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    edge = newEdge
                }
            }
    }
}

private struct VerticalBarPopoverAnchor: View {
    @Binding var isPresented: Bool
    let edge: HorizontalEdge
    let buttonGlobalFrame: CGRect

    var body: some View {
        GeometryReader { container in
            let containerGlobal = container.frame(in: .global)
            let anchorPoint = resolvedAnchorPoint(in: containerGlobal)

            Color.clear
                .frame(width: 1, height: 1)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .popover(
                    isPresented: $isPresented,
                    attachmentAnchor: .rect(.bounds),
                    arrowEdge: edge == .leading ? .leading : .trailing
                ) {
                    ReadingSwitchTipPopover {
                        isPresented = false
                    }
                }
                .position(anchorPoint)
        }
        .allowsHitTesting(false)
    }

    private func resolvedAnchorPoint(in containerGlobal: CGRect) -> CGPoint {
        if buttonGlobalFrame.width > 0, buttonGlobalFrame.height > 0 {
            let x: CGFloat = switch edge {
            case .trailing:
                min(containerGlobal.width, buttonGlobalFrame.minX - containerGlobal.minX)
            case .leading:
                max(0, buttonGlobalFrame.maxX - containerGlobal.minX)
            }
            let y = min(
                max(24, buttonGlobalFrame.midY - containerGlobal.minY),
                max(24, containerGlobal.height - 24)
            )
            return CGPoint(x: x, y: y)
        }
        let fallbackX: CGFloat = edge == .leading ? 0 : containerGlobal.width
        let fallbackY = min(180, containerGlobal.height * 0.25)
        return CGPoint(x: fallbackX, y: fallbackY)
    }
}

private struct JourneyWindingPath: View {
    let look: JourneyPathLook
    let selectedDayNumber: Int?

    private var days: [JourneyDay] { look.days }
    let onSelect: (JourneyDay) -> Void
    let onDismiss: () -> Void
    let onStart: (JourneyDay) -> Void

    static let spacing: CGFloat = 156
    private var spacing: CGFloat { Self.spacing }
    private let amplitude: CGFloat = 96
    private let calloutWidth: CGFloat = 252

    @State private var elevatedDays: Set<Int> = []
    @State private var elevationToken = 0
    @State private var pendingElevationRemoval: (day: Int, token: Int)?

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
                    JourneyDayNode(
                        day: day,
                        playsSeal: look.sealingDay == day.number,
                        playsAwaken: look.awakeningDay == day.number
                    ) {
                        onSelect(day)
                    }
                    .geometryGroup()
                    .position(node)
                    .zIndex(elevatedDays.contains(day.number) || day.number == selectedDayNumber ? 2 : 0)
                    .animation(nil, value: width)
                }
            }
            .overlay(alignment: .topLeading) {
                // Each positioned day fills this stack, so a later day paints
                // over a card attached to an earlier node. Anchors stay mounted
                // so opening a card only scales it; inserting the anchor would
                // animate its offset down from the top of the path.
                ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                    let node = positions[index]
                    lessonCalloutAnchor(
                        day: day,
                        node: node,
                        placeBelow: shouldPlaceCalloutBelow(index: index, nodeY: node.y),
                        showsCallout: day.number == selectedDayNumber,
                        width: width
                    )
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

    private func lessonCalloutAnchor(
        day: JourneyDay,
        node: CGPoint,
        placeBelow: Bool,
        showsCallout: Bool,
        width: CGFloat
    ) -> some View {
        let size = calloutAnchorSize(for: day)
        return Color.clear
            .frame(width: size.width, height: size.height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .overlay(alignment: placeBelow ? .top : .bottom) {
                if showsCallout {
                    anchoredCallout(
                        day: day,
                        node: node,
                        placeBelow: placeBelow,
                        width: width
                    )
                }
            }
            .geometryGroup()
            .offset(x: node.x - size.width / 2, y: node.y - size.height / 2)
            .animation(nil, value: width)
            .allowsHitTesting(showsCallout)
    }

    /// Matches `JourneyDayNode`'s laid-out frame so the card keeps the same
    /// anchor it had when it was an overlay of that node.
    private func calloutAnchorSize(for day: JourneyDay) -> CGSize {
        let height = calloutFrameHeight(for: day)
        return CGSize(width: height - JourneyDayNode.lipDepth * 2, height: height)
    }

    @ViewBuilder
    private func anchoredCallout(day: JourneyDay, node: CGPoint, placeBelow: Bool, width: CGFloat) -> some View {
        let placement = JourneyCalloutPlacement.resolving(
            nodeX: node.x,
            containerWidth: width,
            preferredWidth: calloutWidth
        )
        let drop = calloutFrameHeight(for: day) / 2 + calloutCenterClearance(for: day)
        let bubble = LessonStartCallout(
            day: day,
            caretOffset: placement.caretOffset,
            caretOnTop: placeBelow,
            onStart: { onStart(day) }
        )
        .frame(width: placement.cardWidth)

        VStack(spacing: 0) {
            if placeBelow {
                calloutSpacer(width: placement.cardWidth, height: drop)
                bubble
            } else {
                bubble
                calloutSpacer(width: placement.cardWidth, height: drop)
            }
        }
        .fixedSize()
        .offset(x: placement.xShift)
        .transition(
            .scale(scale: 0.86, anchor: placeBelow ? .top : .bottom)
                .combined(with: .opacity)
        )
    }

    private func calloutSpacer(width: CGFloat, height: CGFloat) -> some View {
        Color.clear
            .frame(width: width, height: height)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }

    private func calloutFrameHeight(for day: JourneyDay) -> CGFloat {
        let diameter: CGFloat = (day.isCurrent || (day.isCompleted && day.isOnCurriculum)) ? 88 : 80
        return diameter + JourneyDayNode.lipDepth * 2
    }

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
}

struct JourneyCalloutPlacement: Equatable {
    let cardWidth: CGFloat
    let xShift: CGFloat
    let caretOffset: CGFloat

    static func resolving(
        nodeX: CGFloat,
        containerWidth: CGFloat,
        preferredWidth: CGFloat = 252,
        margin: CGFloat = 16,
        cornerRadius: CGFloat = 22,
        caretWidth: CGFloat = 22
    ) -> JourneyCalloutPlacement {
        let availableWidth = max(0, containerWidth - margin * 2)
        let cardWidth = min(preferredWidth, availableWidth)
        let half = cardWidth / 2
        let minCenter = half + margin
        let maxCenter = containerWidth - half - margin
        let cardCenterX = minCenter <= maxCenter
            ? min(max(nodeX, minCenter), maxCenter)
            : containerWidth / 2
        let xShift = cardCenterX - nodeX
        let maxCaretOffset = max(0, half - cornerRadius - caretWidth / 2)
        let caretOffset = min(max(-xShift, -maxCaretOffset), maxCaretOffset)
        return JourneyCalloutPlacement(
            cardWidth: cardWidth,
            xShift: xShift,
            caretOffset: caretOffset
        )
    }
}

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

    private var focusRingOffset: CGFloat { Self.lipDepth / 2 }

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

    private var isAccented: Bool {
        day.isCurrent || showsCompletionCheck
    }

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
    var fillIndex: Int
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

private final class JourneyScrollSample: ObservableObject {
    @Published private(set) var offsetY: CGFloat = 0
    @Published private(set) var viewportHeight: CGFloat = 0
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

private struct ReturnToPlaceArrow: View {
    @ObservedObject var sample: JourneyScrollSample
    var nodeY: CGFloat
    var reduceMotion: Bool
    var onReturn: () -> Void

    @State private var shown = false
    @State private var pointsUp = true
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
