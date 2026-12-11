import SwiftData
import SwiftUI
import WebKit

struct CatechismReaderView: View {
    let url: URL
    var readingTitle: String? = nil
    var dayNumber: Int? = nil
    var canonicalDay: Int? = nil

    @Environment(\.dismiss) private var dismiss
    @Namespace private var completeTransition
    @State private var pageLoad: CatechismPageLoad = .loading
    @State private var sittingFinish: SittingFinish?
    @State private var showingEarlyExitWarning = false
    @State private var confirmsExit = false
    @State private var readingStartedAt = Date.now

    var body: some View {
        readingPage
            .background(ColumnaPalette.vaticanField.ignoresSafeArea())
            .fullScreenCover(item: $sittingFinish) { finish in
                PostReadingCover(
                    finish: finish,
                    readingText: .catechism,
                    readingTitle: readingTitle,
                    dayNumber: dayNumber,
                    sourceURL: url,
                    completeTransition: completeTransition,
                    onDismissReader: { dismiss() }
                )
                .presentationBackground(ColumnaPalette.parchment)
                .interactiveDismissDisabled()
            }
            .fullScreenCover(isPresented: $showingEarlyExitWarning) {
                ReadingExitWarningView(
                    readingTitle: readingTitle,
                    dayNumber: dayNumber,
                    onContinue: { showingEarlyExitWarning = false },
                    onExit: { dismiss() }
                )
                .presentationBackground(ColumnaPalette.parchment)
                .interactiveDismissDisabled()
            }
            .interactiveDismissDisabled(confirmsExit)
            .task {
                try? await Task.sleep(for: .seconds(ReadingExitWarningView.minimumOpenInterval))
                confirmsExit = true
            }
    }

    private func closeReading() {
        if Date.now.timeIntervalSince(readingStartedAt) >= ReadingExitWarningView.minimumOpenInterval {
            showingEarlyExitWarning = true
        } else {
            dismiss()
        }
    }

    private static let inwardRadius: CGFloat = 24

    private var readingPage: some View {
        VStack(spacing: 0) {
            topBar

            ZStack {
                CatechismWebView(url: url, pageLoad: $pageLoad)

                if pageLoad == .loading {
                    ProgressView()
                        .tint(ColumnaPalette.bronzeDeep)
                        .controlSize(.large)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.top, -Self.inwardRadius)
            .padding(.bottom, -Self.inwardRadius)
            .zIndex(-1)

            bottomBar
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Button("Close") { closeReading() }
                .font(.body.weight(.semibold))
                .foregroundStyle(ColumnaPalette.bronzeDeep)

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 2) {
                if let dayNumber {
                    Text("Day \(dayNumber)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ColumnaPalette.ink)
                }
                if let readingTitle, !readingTitle.isEmpty {
                    Text(readingTitle)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(ColumnaPalette.inkMuted)
                        .lineLimit(1)
                }
            }
            .accessibilityElement(children: .combine)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 10)
        .padding(.bottom, Self.inwardRadius)
        .background {
            ReaderChromeInwardEdge(radius: Self.inwardRadius, edge: .bottom)
                .fill(ColumnaPalette.vaticanField)
                .ignoresSafeArea(edges: .top)
        }
        .contentShape(ReaderChromeInwardEdge(radius: Self.inwardRadius, edge: .bottom))
    }

    private func considerSectionCompletion(canonicalDay: Int) -> (JourneySectionCompletion, Int)? {
        guard let completion = CatechismCatalog.sectionCompletion(afterFinishingCanonicalDay: canonicalDay) else {
            return nil
        }
        guard JourneyProgress.recordPartCompletion(completion.finishedPartName) else {
            return nil
        }
        return (completion, ReadingXP.awardSectionBonus())
    }

    private func recordReadingPace(elapsed: TimeInterval) {
        let sitting: CurriculumDay?
        if let canonical = resolvedCanonicalDay {
            sitting = CatechismCatalog.days.first { $0.canonicalDay == canonical }
        } else if let dayNumber {
            sitting = CatechismCatalog.day(dayNumber)
        } else {
            sitting = nil
        }
        guard let sitting, let part = CatechismCatalog.part(containingDay: sitting.day) else { return }
        let done = JourneyProgress.completedCanonicalDays()
        let hadPrior = CatechismCatalog.days.contains {
            part.contains(day: $0.day) && done.contains($0.canonicalDay) && $0.canonicalDay != sitting.canonicalDay
        }
        ReadingPace.record(
            sittingID: ReadingPace.catechismSittingID(sitting.canonicalDay),
            containerID: ReadingPace.catechismContainerID(part.name),
            duration: elapsed,
            isFirstInContainer: !hadPrior
        )
    }

    private var resolvedCanonicalDay: Int? {
        canonicalDay ?? dayNumber.flatMap { CatechismCatalog.day($0)?.canonicalDay }
    }

    private var bottomBar: some View {
        Button("Mark complete") {
            guard pageLoad == .ready else { return }
            ColumnaSound.complete.play()
            let elapsed = Date.now.timeIntervalSince(readingStartedAt)
            let didExtendStreak = !ReadingStreak.snapshot().completedToday
            ReadingStreak.recordCompletion()
            let earnedXP = ReadingXP.awardCompletion()
            var streakCount = 0
            var streakDays: [Date] = []
            if didExtendStreak {
                let snapshot = ReadingStreak.snapshot()
                streakCount = snapshot.count
                streakDays = snapshot.completedDays
            }
            var sectionCompletion: JourneySectionCompletion?
            var sectionBonusXP = 0
            if let canonical = resolvedCanonicalDay {
                JourneyProgress.recordSittingCompletion(canonical)
                if let result = considerSectionCompletion(canonicalDay: canonical) {
                    sectionCompletion = result.0
                    sectionBonusXP = result.1
                }
            } else if let dayNumber {
                JourneyProgress.recordDayCompletion(dayNumber)
                if let canonical = CatechismCatalog.day(dayNumber)?.canonicalDay,
                   let result = considerSectionCompletion(canonicalDay: canonical) {
                    sectionCompletion = result.0
                    sectionBonusXP = result.1
                }
            }
            recordReadingPace(elapsed: elapsed)
            sittingFinish = SittingFinish(
                earnedXP: earnedXP,
                elapsedTime: elapsed,
                sectionBonusXP: sectionBonusXP,
                sectionCompletion: sectionCompletion,
                didExtendStreak: didExtendStreak,
                streakCount: streakCount,
                streakDays: streakDays
            )
        }
        .buttonStyle(ColumnaPrimaryButtonStyle())
        .disabled(pageLoad != .ready)
        .zoomTransitionSource(id: "sittingComplete", in: completeTransition)
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .padding(.top, Self.inwardRadius)
        .accessibilityHint("Shows a confirmation that this reading is finished.")
        .background {
            ReaderChromeInwardEdge(radius: Self.inwardRadius, edge: .top)
                .fill(ColumnaPalette.vaticanField)
                .ignoresSafeArea(edges: .bottom)
        }
        .contentShape(ReaderChromeInwardEdge(radius: Self.inwardRadius, edge: .top))
    }
}

struct SittingFinish: Identifiable {
    let id = UUID()
    let earnedXP: Int
    let elapsedTime: TimeInterval
    let sectionBonusXP: Int
    let sectionCompletion: JourneySectionCompletion?
    let didExtendStreak: Bool
    let streakCount: Int
    let streakDays: [Date]
}

struct PostReadingCover: View {
    let finish: SittingFinish
    let readingText: ReadingText
    let readingTitle: String?
    let dayNumber: Int?
    let sourceURL: URL
    let completeTransition: Namespace.ID
    let onDismissReader: () -> Void

    @State private var phase = Phase.sitting
    @State private var journeyProgress: ReadingJourneyProgress?

    private enum Phase {
        case sitting
        case progress
        case section
        case streak
    }

    var body: some View {
        Group {
            switch phase {
            case .sitting:
                ReadingCompleteView(
                    readingTitle: readingTitle,
                    dayNumber: dayNumber,
                    sourceURL: sourceURL,
                    earnedXP: finish.earnedXP,
                    elapsedTime: finish.elapsedTime,
                    onContinue: continueAfterSitting
                )
                .zoomNavigationTransition(sourceID: "sittingComplete", in: completeTransition)
            case .progress:
                if let journeyProgress {
                    ReadingProgressView(
                        progress: journeyProgress,
                        readingTitle: readingTitle,
                        dayNumber: dayNumber,
                        sourceURL: sourceURL,
                        onContinue: continueAfterProgress
                    )
                }
            case .section:
                if let completion = finish.sectionCompletion {
                    SectionCompleteView(
                        completion: completion,
                        earnedXP: finish.sectionBonusXP,
                        onContinue: continueAfterSection
                    )
                }
            case .streak:
                StreakIgnitionView(
                    isLit: true,
                    streakCount: finish.streakCount,
                    completedDays: finish.streakDays,
                    buttonTitle: "Continue",
                    onFinish: {
                        ColumnaSound.tap.play()
                        onDismissReader()
                    }
                )
                .id(finish.streakCount)
                .background(ColumnaPalette.parchment.ignoresSafeArea())
            }
        }
    }

    private func continueAfterSitting() {
        if let journeyProgress = ReadingJourneyProgress.current(text: readingText, dayNumber: dayNumber) {
            self.journeyProgress = journeyProgress
            withAnimation(.easeInOut(duration: 0.28)) {
                phase = .progress
            }
        } else {
            continueAfterProgress()
        }
    }

    private func continueAfterProgress() {
        if finish.sectionCompletion != nil {
            withAnimation(.easeInOut(duration: 0.28)) {
                phase = .section
            }
        } else {
            continueAfterSection()
        }
    }

    private func continueAfterSection() {
        if finish.didExtendStreak {
            withAnimation(.easeInOut(duration: 0.28)) {
                phase = .streak
            }
        } else {
            onDismissReader()
        }
    }
}

struct ReaderChromeInwardEdge: Shape {
    enum Edge {
        case top
        case bottom
    }

    var radius: CGFloat
    var edge: Edge

    func path(in rect: CGRect) -> Path {
        let r = min(max(radius, 0), min(rect.width, rect.height) / 2)
        let k = r * 0.5522847498
        var path = Path()

        switch edge {
        case .bottom:
            let innerY = rect.maxY - r
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addCurve(
                to: CGPoint(x: rect.maxX - r, y: innerY),
                control1: CGPoint(x: rect.maxX, y: rect.maxY - k),
                control2: CGPoint(x: rect.maxX - r + k, y: innerY)
            )
            path.addLine(to: CGPoint(x: rect.minX + r, y: innerY))
            path.addCurve(
                to: CGPoint(x: rect.minX, y: rect.maxY),
                control1: CGPoint(x: rect.minX + r - k, y: innerY),
                control2: CGPoint(x: rect.minX, y: rect.maxY - k)
            )
            path.closeSubpath()

        case .top:
            let innerY = rect.minY + r
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addCurve(
                to: CGPoint(x: rect.maxX - r, y: innerY),
                control1: CGPoint(x: rect.maxX, y: rect.minY + k),
                control2: CGPoint(x: rect.maxX - r + k, y: innerY)
            )
            path.addLine(to: CGPoint(x: rect.minX + r, y: innerY))
            path.addCurve(
                to: CGPoint(x: rect.minX, y: rect.minY),
                control1: CGPoint(x: rect.minX + r - k, y: innerY),
                control2: CGPoint(x: rect.minX, y: rect.minY + k)
            )
            path.closeSubpath()
        }

        return path
    }
}

enum CatechismPageLoad: Equatable {
    case loading
    case ready
    case unavailable
}

struct CatechismWebView: View {
    let url: URL
    @Binding var pageLoad: CatechismPageLoad
    @Environment(\.colorScheme) private var colorScheme
    @Query private var preferences: [ReaderPreferences]
    @State private var retryID = UUID()

    private var readingSize: Double {
        ReaderZoom.clamp(preferences.first?.readingSize ?? ReaderZoom.defaultValue)
    }

    var body: some View {
        ZStack {
            CatechismWebViewRepresentable(
                url: url,
                readingSize: readingSize,
                colorScheme: colorScheme,
                retryID: retryID,
                pageLoad: $pageLoad
            )
            .accessibilityHidden(pageLoad == .unavailable)

            if pageLoad == .unavailable {
                connectionFailure
            }
        }
    }

    private var connectionFailure: some View {
        VStack(spacing: 14) {
            Image(systemName: "wifi.slash")
                .font(.title2)
                .foregroundStyle(ColumnaPalette.inkMuted)
            Text("Could not connect")
                .font(.headline)
                .foregroundStyle(ColumnaPalette.ink)
            Text("The Holy See's page didn't respond. Check your connection and try again.")
                .font(.footnote)
                .foregroundStyle(ColumnaPalette.inkMuted)
                .multilineTextAlignment(.center)
            Button("Try again") {
                ColumnaSound.tap.play()
                pageLoad = .loading
                retryID = UUID()
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(ColumnaPalette.bronzeDeep)
            .padding(.top, 4)
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ColumnaPalette.vaticanField)
    }
}

private enum VaticanPageField {
    private static let lightFieldHex = "EFD49D"
    private static let darkFieldHex = "1F1A14"
    private static let darkInkHex = "F0E8DB"
    private static let darkLinkHex = "C79452"

    static func script(isDark: Bool) -> String {
        let fieldHex = isDark ? darkFieldHex : lightFieldHex
        let css: String
        if isDark {
            css = "html, body { background-color: #\(fieldHex) !important; background-image: none !important; color: #\(darkInkHex) !important; } font, p, td, div, span, center, b, i, strong, em, li, h1, h2, h3, h4, h5, h6 { color: #\(darkInkHex) !important; } a, a font { color: #\(darkLinkHex) !important; }"
        } else {
            css = "html, body { background-color: #\(fieldHex) !important; background-image: none !important; }"
        }
        return """
        (function () {
          var css = '\(css)';
          var style = document.getElementById('columna-page-field');
          if (!style) {
            style = document.createElement('style');
            style.id = 'columna-page-field';
            (document.head || document.documentElement).appendChild(style);
          }
          style.textContent = css;
          var body = document.body;
          if (!body) { return; }
          body.removeAttribute('background');
          body.bgColor = '#\(fieldHex)';
        })();
        """
    }

    static func apply(to webView: WKWebView, isDark: Bool) {
        let traits = UITraitCollection(userInterfaceStyle: isDark ? .dark : .light)
        let field = UIColor(ColumnaPalette.vaticanField).resolvedColor(with: traits)
        webView.isOpaque = true
        webView.backgroundColor = field
        webView.underPageBackgroundColor = field
        let scrollView = webView.scrollView
        scrollView.backgroundColor = field
        scrollView.alwaysBounceHorizontal = false
        if #available(iOS 26, *) {
            scrollView.topEdgeEffect.isHidden = true
            scrollView.bottomEdgeEffect.isHidden = true
            scrollView.leftEdgeEffect.isHidden = true
            scrollView.rightEdgeEffect.isHidden = true
        }
    }
}

private enum VaticanTextAutosizePin {
    static let script = """
    (function () {
      var root = document.documentElement;
      if (root) {
        var adjust = root.style.getPropertyValue('-webkit-text-size-adjust');
        if (adjust) {
          root.style.setProperty('text-size-adjust', adjust, 'important');
        }
      }
      var css = [
        'font[size="1"], font[size="-2"] { font-size: 0.63em !important; }',
        'font[size="2"], font[size="-1"] { font-size: 0.82em !important; }',
        'font[size="3"] { font-size: 1em !important; }',
        'font[size="4"], font[size="+1"] { font-size: 1.17em !important; }',
        'font[size="5"], font[size="+2"] { font-size: 1.5em !important; }',
        'font[size="6"], font[size="+3"] { font-size: 2em !important; }',
        'font[size="7"], font[size="+4"] { font-size: 3em !important; }',
        'font[size="2"] a, font[size="-1"] a { font-size: inherit !important; }',
        'center > font[size="2"] { font-size: 0.82em !important; }',
        'sup { font-size: 0.75em !important; vertical-align: super !important; }',
        'p.MsoNormal > b { font-size: 1em !important; }'
      ].join('\\n');
      var style = document.getElementById('columna-autosize-pin');
      if (!style) {
        style = document.createElement('style');
        style.id = 'columna-autosize-pin';
        (document.head || document.documentElement).appendChild(style);
      }
      style.textContent = css;
    })();
    """
}

private struct CatechismWebViewRepresentable: UIViewRepresentable {
    let url: URL
    var readingSize: Double
    var colorScheme: ColorScheme
    var retryID: UUID
    @Binding var pageLoad: CatechismPageLoad

    func makeCoordinator() -> Coordinator {
        Coordinator(
            url: url,
            pageLoad: $pageLoad,
            readingSize: readingSize,
            isDark: colorScheme == .dark,
            retryID: retryID
        )
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.preferredContentMode = .mobile
        context.coordinator.installUserScripts(in: configuration.userContentController)

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        VaticanPageField.apply(to: webView, isDark: context.coordinator.isDark)
        context.coordinator.beginLoad(in: webView)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.pageLoad = $pageLoad
        context.coordinator.url = url
        let isDark = colorScheme == .dark
        let appearanceChanged = context.coordinator.isDark != isDark
        context.coordinator.isDark = isDark
        VaticanPageField.apply(to: webView, isDark: isDark)
        if context.coordinator.retryID != retryID {
            context.coordinator.retryID = retryID
            context.coordinator.beginLoad(in: webView)
        }
        if appearanceChanged || context.coordinator.readingSize != readingSize {
            context.coordinator.readingSize = readingSize
            context.coordinator.installUserScripts(in: webView.configuration.userContentController)
            context.coordinator.applyPageScripts(to: webView)
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        static let connectionTimeout: TimeInterval = 20

        var url: URL
        var pageLoad: Binding<CatechismPageLoad>
        var readingSize: Double
        var isDark: Bool
        var retryID: UUID
        private var gaveUp = false
        private var hasDisplayedPage = false
        private var timeoutItem: DispatchWorkItem?

        init(
            url: URL,
            pageLoad: Binding<CatechismPageLoad>,
            readingSize: Double,
            isDark: Bool,
            retryID: UUID
        ) {
            self.url = url
            self.pageLoad = pageLoad
            self.readingSize = readingSize
            self.isDark = isDark
            self.retryID = retryID
        }

        deinit {
            timeoutItem?.cancel()
        }

        func beginLoad(in webView: WKWebView) {
            gaveUp = false
            pageLoad.wrappedValue = .loading
            armConnectionTimeout(for: webView)
            var request = URLRequest(url: url)
            request.timeoutInterval = Self.connectionTimeout
            webView.load(request)
        }

        private var textSizeScript: String {
            ReaderZoom.textSizeScript(percent: ReaderZoom.textSizePercent(for: readingSize))
        }

        private var pageFieldScript: String {
            VaticanPageField.script(isDark: isDark)
        }

        func installUserScripts(in controller: WKUserContentController) {
            controller.removeAllUserScripts()
            controller.addUserScript(
                WKUserScript(source: textSizeScript, injectionTime: .atDocumentStart, forMainFrameOnly: false)
            )
            controller.addUserScript(
                WKUserScript(source: pageFieldScript, injectionTime: .atDocumentStart, forMainFrameOnly: true)
            )
            if #available(iOS 27.3, *) {
                controller.addUserScript(
                    WKUserScript(
                        source: VaticanTextAutosizePin.script,
                        injectionTime: .atDocumentStart,
                        forMainFrameOnly: true
                    )
                )
            }
        }

        func applyPageScripts(to webView: WKWebView) {
            webView.evaluateJavaScript(textSizeScript)
            webView.evaluateJavaScript(pageFieldScript)
            if #available(iOS 27.3, *) {
                webView.evaluateJavaScript(VaticanTextAutosizePin.script)
            }
            VaticanPageField.apply(to: webView, isDark: isDark)
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            guard !gaveUp else { return }
            pageLoad.wrappedValue = .loading
            armConnectionTimeout(for: webView)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard !gaveUp else { return }
            timeoutItem?.cancel()
            hasDisplayedPage = true
            applyPageScripts(to: webView)
            pageLoad.wrappedValue = .ready
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            handleLoadFailure(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            handleLoadFailure(error)
        }

        private func armConnectionTimeout(for webView: WKWebView) {
            timeoutItem?.cancel()
            let item = DispatchWorkItem { [weak self, weak webView] in
                guard let self else { return }
                webView?.stopLoading()
                if self.hasDisplayedPage {
                    self.pageLoad.wrappedValue = .ready
                    return
                }
                self.markUnavailable()
            }
            timeoutItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.connectionTimeout, execute: item)
        }

        private func handleLoadFailure(_ error: Error) {
            timeoutItem?.cancel()
            if gaveUp || isCancellation(error) { return }
            if hasDisplayedPage {
                pageLoad.wrappedValue = .ready
                return
            }
            markUnavailable()
        }

        private func markUnavailable() {
            gaveUp = true
            timeoutItem?.cancel()
            pageLoad.wrappedValue = .unavailable
        }

        private func isCancellation(_ error: Error) -> Bool {
            let nsError = error as NSError
            return nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let destination = navigationAction.request.url else {
                decisionHandler(.cancel)
                return
            }

            if isVaticanHost(destination) || destination.scheme == "about" {
                decisionHandler(.allow)
                return
            }

            if let scheme = destination.scheme, ["http", "https"].contains(scheme) {
                UIApplication.shared.open(destination)
                decisionHandler(.cancel)
                return
            }

            decisionHandler(.cancel)
        }

        private func isVaticanHost(_ url: URL) -> Bool {
            (url.host ?? "").localizedCaseInsensitiveContains("vatican.va")
        }
    }
}

#Preview {
    CatechismReaderView(url: CatechismSource.defaultPage, readingTitle: "The desire for God", dayNumber: 1)
        .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
