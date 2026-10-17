//
//  CatechismReaderView.swift
//  Columna
//
//  In-app WKWebView for official CCC pages, presented as a full-screen
//  page. Top and bottom chrome scoop inward where they meet the site.
//  Catechism body text stays on vatican.va.
//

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
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .fullScreenCover(item: $sittingFinish) { finish in
                PostReadingCover(
                    finish: finish,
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
                .fill(ColumnaPalette.parchment)
                .shadow(color: ColumnaPalette.ink.opacity(0.08), radius: 10, y: 4)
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

    private var resolvedCanonicalDay: Int? {
        canonicalDay ?? dayNumber.flatMap { CatechismCatalog.day($0)?.canonicalDay }
    }

    /// A sitting can be marked complete once. Rereads, including lookup from
    /// Pillars, do not award XP or extend the streak again.
    private var canMarkComplete: Bool {
        guard let canonical = resolvedCanonicalDay else { return true }
        return !JourneyProgress.completedCanonicalDays().contains(canonical)
    }

    private var bottomBar: some View {
        Button(canMarkComplete ? "Mark complete" : "Done") {
            guard canMarkComplete else {
                dismiss()
                return
            }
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
        .disabled(canMarkComplete && pageLoad != .ready)
        .zoomTransitionSource(id: "sittingComplete", in: completeTransition)
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .padding(.top, Self.inwardRadius)
        .accessibilityHint(
            canMarkComplete
                ? "Shows a confirmation that this reading is finished."
                : "Closes this reading."
        )
        .background {
            ReaderChromeInwardEdge(radius: Self.inwardRadius, edge: .top)
                .fill(ColumnaPalette.parchment)
                .shadow(color: ColumnaPalette.ink.opacity(0.08), radius: 10, y: -4)
                .ignoresSafeArea(edges: .bottom)
        }
        .contentShape(ReaderChromeInwardEdge(radius: Self.inwardRadius, edge: .top))
    }
}

/// Awards captured at Mark complete, presented as the cover item so the
/// celebration is not built from the previous render’s zeros.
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
    let readingTitle: String?
    let dayNumber: Int?
    let sourceURL: URL
    let completeTransition: Namespace.ID
    let onDismissReader: () -> Void

    @State private var phase = Phase.sitting

    private enum Phase {
        case sitting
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

/// Parchment chrome whose inner edge scoops around the page — concave
/// corners where the bar meets the website.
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

/// Shared vatican.va frame. Also embedded in onboarding for the Day 1 demo.
/// Reading size always comes from the SwiftData `ReaderPreferences` row.
struct CatechismWebView: View {
    let url: URL
    @Binding var pageLoad: CatechismPageLoad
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
        .background(ColumnaPalette.parchment)
    }
}

private struct CatechismWebViewRepresentable: UIViewRepresentable {
    let url: URL
    var readingSize: Double
    var retryID: UUID
    @Binding var pageLoad: CatechismPageLoad

    func makeCoordinator() -> Coordinator {
        Coordinator(url: url, pageLoad: $pageLoad, readingSize: readingSize, retryID: retryID)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.preferredContentMode = .mobile
        context.coordinator.installTextSizeScript(in: configuration.userContentController)

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = true
        webView.backgroundColor = UIColor(ColumnaPalette.parchment)
        webView.scrollView.backgroundColor = UIColor(ColumnaPalette.parchment)
        context.coordinator.beginLoad(in: webView)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.pageLoad = $pageLoad
        context.coordinator.url = url
        if context.coordinator.retryID != retryID {
            context.coordinator.retryID = retryID
            context.coordinator.beginLoad(in: webView)
        }
        if context.coordinator.readingSize != readingSize {
            context.coordinator.readingSize = readingSize
            context.coordinator.installTextSizeScript(in: webView.configuration.userContentController)
            context.coordinator.applyTextSize(to: webView)
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        /// A hung vatican.va request never fails on its own. Stop waiting and
        /// surface the connection state instead of a blank page.
        static let connectionTimeout: TimeInterval = 20

        var url: URL
        var pageLoad: Binding<CatechismPageLoad>
        var readingSize: Double
        var retryID: UUID
        private var gaveUp = false
        private var hasDisplayedPage = false
        private var timeoutItem: DispatchWorkItem?

        init(url: URL, pageLoad: Binding<CatechismPageLoad>, readingSize: Double, retryID: UUID) {
            self.url = url
            self.pageLoad = pageLoad
            self.readingSize = readingSize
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

        /// Runs at document start so the first paint already uses the chosen
        /// size, and is refreshed whenever the size changes so in-page
        /// navigation (Previous / Next links) keeps it.
        func installTextSizeScript(in controller: WKUserContentController) {
            controller.removeAllUserScripts()
            controller.addUserScript(
                WKUserScript(source: textSizeScript, injectionTime: .atDocumentStart, forMainFrameOnly: false)
            )
        }

        func applyTextSize(to webView: WKWebView) {
            webView.evaluateJavaScript(textSizeScript)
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
            applyTextSize(to: webView)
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
