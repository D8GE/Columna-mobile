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
    var sitting: SittingFocus? = nil

    @Environment(\.dismiss) private var dismiss
    @Namespace private var completeTransition
    @State private var isLoading = true
    @State private var isComplete = false
    @State private var showingStreakIgnition = false
    @State private var didExtendStreak = false
    @State private var streakCount = 0
    @State private var streakDays: [Date] = []

    var body: some View {
        readingPage
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .fullScreenCover(isPresented: $isComplete) {
                postReadingCover
                    .presentationBackground(ColumnaPalette.parchment)
                    .interactiveDismissDisabled()
            }
    }

    @ViewBuilder
    private var postReadingCover: some View {
        if showingStreakIgnition {
            StreakIgnitionView(
                isLit: true,
                streakCount: streakCount,
                completedDays: streakDays,
                buttonTitle: "Continue",
                onFinish: { dismiss() }
            )
            .id(streakCount)
            .background(ColumnaPalette.parchment.ignoresSafeArea())
        } else {
            ReadingCompleteView(
                readingTitle: readingTitle,
                dayNumber: dayNumber,
                sourceURL: url,
                onContinue: continueAfterCompletion
            )
            .navigationTransition(.zoom(sourceID: "sittingComplete", in: completeTransition))
        }
    }

    private func continueAfterCompletion() {
        if didExtendStreak {
            withAnimation(.easeInOut(duration: 0.28)) {
                showingStreakIgnition = true
            }
        } else {
            dismiss()
        }
    }

    private static let inwardRadius: CGFloat = 24

    private var readingPage: some View {
        VStack(spacing: 0) {
            topBar

            ZStack {
                CatechismWebView(url: url, sitting: sitting, isLoading: $isLoading)

                if isLoading {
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
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Button("Close") { dismiss() }
                    .font(.body.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.bronzeDeep)

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 2) {
                    if let dayNumber {
                        Text(dayChromeTitle(dayNumber))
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

            if let sitting, sitting.needsPageGuidance {
                sittingGuidance(sitting)
            }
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

    private func sittingGuidance(_ sitting: SittingFocus) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Read \(sitting.rangeLabel)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ColumnaPalette.ink)
            if let pagePartLabel = sitting.pagePartLabel {
                Text(pagePartLabel)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(ColumnaPalette.inkMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(ColumnaPalette.bronze.opacity(0.16))
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(sitting.instruction)
    }

    private func dayChromeTitle(_ dayNumber: Int) -> String {
        if let sitting {
            return "Day \(dayNumber) · \(sitting.rangeLabel)"
        }
        return "Day \(dayNumber)"
    }

    private var bottomBar: some View {
        Button("Mark complete") {
            didExtendStreak = !ReadingStreak.snapshot().completedToday
            ReadingStreak.recordCompletion()
            if didExtendStreak {
                let snapshot = ReadingStreak.snapshot()
                streakCount = snapshot.count
                streakDays = snapshot.completedDays
            }
            if let dayNumber {
                JourneyProgress.recordDayCompletion(dayNumber)
            }
            showingStreakIgnition = false
            isComplete = true
        }
        .buttonStyle(ColumnaPrimaryButtonStyle())
        .matchedTransitionSource(id: "sittingComplete", in: completeTransition)
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .padding(.top, Self.inwardRadius)
        .accessibilityHint("Shows a confirmation that this reading is finished.")
        .background {
            ReaderChromeInwardEdge(radius: Self.inwardRadius, edge: .top)
                .fill(ColumnaPalette.parchment)
                .shadow(color: ColumnaPalette.ink.opacity(0.08), radius: 10, y: -4)
                .ignoresSafeArea(edges: .bottom)
        }
        .contentShape(ReaderChromeInwardEdge(radius: Self.inwardRadius, edge: .top))
    }
}

/// Parchment chrome whose inner edge scoops around the page — concave
/// corners where the bar meets the website.
private struct ReaderChromeInwardEdge: Shape {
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

/// Shared vatican.va frame. Also embedded in onboarding for the Day 1 demo.
/// Reading size always comes from the SwiftData `ReaderPreferences` row.
struct CatechismWebView: View {
    let url: URL
    var sitting: SittingFocus? = nil
    @Binding var isLoading: Bool
    @Query private var preferences: [ReaderPreferences]

    private var readingSize: Double {
        ReaderZoom.clamp(preferences.first?.readingSize ?? ReaderZoom.defaultValue)
    }

    var body: some View {
        CatechismWebViewRepresentable(
            url: url,
            sitting: sitting,
            readingSize: readingSize,
            isLoading: $isLoading
        )
    }
}

private struct CatechismWebViewRepresentable: UIViewRepresentable {
    let url: URL
    var sitting: SittingFocus?
    var readingSize: Double
    @Binding var isLoading: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(isLoading: $isLoading, readingSize: readingSize, sitting: sitting, pageURL: url)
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
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.isLoading = $isLoading
        context.coordinator.sitting = sitting
        context.coordinator.pageURL = url
        if context.coordinator.readingSize != readingSize {
            context.coordinator.readingSize = readingSize
            context.coordinator.installTextSizeScript(in: webView.configuration.userContentController)
            context.coordinator.applyTextSize(to: webView)
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var isLoading: Binding<Bool>
        var readingSize: Double
        var sitting: SittingFocus?
        var pageURL: URL

        init(isLoading: Binding<Bool>, readingSize: Double, sitting: SittingFocus?, pageURL: URL) {
            self.isLoading = isLoading
            self.readingSize = readingSize
            self.sitting = sitting
            self.pageURL = pageURL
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
            isLoading.wrappedValue = true
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            applyTextSize(to: webView)
            applySittingFocus(to: webView)
            isLoading.wrappedValue = false
        }

        /// Highlight this sitting only while still on the day's Vatican page.
        /// Previous / Next in the archive leaves the range behind.
        private func applySittingFocus(to webView: WKWebView) {
            guard let sitting, sitting.needsPageGuidance else { return }
            guard isSameVaticanPage(webView.url, as: pageURL) else { return }
            webView.evaluateJavaScript(sitting.highlightScript)
        }

        private func isSameVaticanPage(_ loaded: URL?, as intended: URL) -> Bool {
            guard let loaded else { return false }
            return normalizedPagePath(loaded) == normalizedPagePath(intended)
        }

        private func normalizedPagePath(_ url: URL) -> String {
            url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")).lowercased()
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            isLoading.wrappedValue = false
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            isLoading.wrappedValue = false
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
    CatechismReaderView(
        url: CatechismSource.url(forDay: 421),
        readingTitle: "Article 1 IN THE OLD TESTAMENT",
        dayNumber: 421,
        sitting: SittingFocus.forDay(421)
    )
    .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
