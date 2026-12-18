import WebKit
import XCTest
@testable import Columna

@MainActor
final class ReaderZoomWebViewTests: XCTestCase {
    private final class NavigationWaiter: NSObject, WKNavigationDelegate {
        var onFinish: (() -> Void)?

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            onFinish?()
            onFinish = nil
        }
    }

    private static let vaticanSampleHTML = """
    <!DOCTYPE HTML PUBLIC "-//W3C//DTD HTML 3.2 Final//EN">
    <html>
    <head><title>Catechism</title></head>
    <body>
    <basefont size="3">
    <table width="100%">
      <tr>
        <td id="plainCell">Plain table text</td>
        <td>
          <font id="bannerTitle" size="+1">Catechism of the Catholic Church</font><br>
          <font id="bannerSub" size="-2" face="Verdana">IntraText - Text</font>
        </td>
      </tr>
    </table>
    <font face="Verdana">
      <font size="1">
        <ul type="square"><li id="crumb">Paragraph 2. THE FATHER</li></ul>
      </font>
      <center>
        <font size="2"><b><a id="prevLink" href="#prev">Previous</a></b> - <b><a id="nextLink" href="#next">Next</a></b></font>
      </center>
    </font>
    <hr size="1">
    <p class="MsoNormal"><b id="headingBold" style="mso-bidi-font-weight:normal">Paragraph 2. THE FATHER</b></p>
    <p id="subheading" class="MsoNormal">I. "IN THE NAME OF THE FATHER"</p>
    <p id="paragraph" class="MsoNormal">232 Christians are baptized.<font face="Verdana" size="2"><sup><a id="supLink" href="#fn">53</a></sup></font></p>
    <font size="3"><b><a id="fnNum" href="#ref">53</a></b></font><font id="fnText" face="Verdana" size="1"> Mt 28:19.</font>
    </body>
    </html>
    """

    func testVaticanHTMLScalesWithoutPercentageTextSizeAdjustCompounding() async throws {
        let initialPercent = ReaderZoom.textSizePercent(for: ReaderZoom.defaultValue)
        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences.preferredContentMode = .mobile
        config.userContentController.addUserScript(
            WKUserScript(
                source: ReaderZoom.textSizeScript(percent: initialPercent),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: false
            )
        )

        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 393, height: 852), configuration: config)
        let waiter = NavigationWaiter()
        webView.navigationDelegate = waiter

        await withCheckedContinuation { continuation in
            waiter.onFinish = { continuation.resume() }
            webView.loadHTMLString(Self.vaticanSampleHTML, baseURL: nil)
        }

        _ = try await webView.evaluateJavaScript(ReaderZoom.textSizeScript(percent: initialPercent))

        let adjust = try await evalString(
            webView,
            "getComputedStyle(document.documentElement).getPropertyValue('-webkit-text-size-adjust')"
        )
        XCTAssertEqual(adjust, "none")

        try await assertSizes(in: webView, percent: initialPercent)

        let largePercent = ReaderZoom.textSizePercent(for: 1.0)
        _ = try await webView.evaluateJavaScript(ReaderZoom.textSizeScript(percent: largePercent))
        try await assertSizes(in: webView, percent: largePercent)

        let smallPercent = ReaderZoom.textSizePercent(for: 0.0)
        _ = try await webView.evaluateJavaScript(ReaderZoom.textSizeScript(percent: smallPercent))
        try await assertSizes(in: webView, percent: smallPercent)
    }

    func testVaticanPageFieldUsesAppParchmentInLightAndDarkModes() async throws {
        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences.preferredContentMode = .mobile
        config.userContentController.addUserScript(
            WKUserScript(
                source: VaticanPageField.script(isDark: false),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
        )

        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 393, height: 852), configuration: config)
        let waiter = NavigationWaiter()
        webView.navigationDelegate = waiter
        VaticanPageField.apply(to: webView, isDark: false)

        await withCheckedContinuation { continuation in
            waiter.onFinish = { continuation.resume() }
            webView.loadHTMLString(Self.vaticanSampleHTML, baseURL: nil)
        }

        _ = try await webView.evaluateJavaScript(VaticanPageField.script(isDark: false))
        let lightBackground = try await evalString(
            webView,
            "getComputedStyle(document.body).backgroundColor"
        )
        XCTAssertEqual(lightBackground, "rgb(247, 240, 224)")
        XCTAssertEqual(
            webView.backgroundColor,
            ColumnaPalette.parchmentUIColor.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
        )

        VaticanPageField.apply(to: webView, isDark: true)
        _ = try await webView.evaluateJavaScript(VaticanPageField.script(isDark: true))
        let darkBackground = try await evalString(
            webView,
            "getComputedStyle(document.body).backgroundColor"
        )
        XCTAssertEqual(darkBackground, "rgb(31, 26, 20)")
        XCTAssertEqual(
            webView.backgroundColor,
            ColumnaPalette.parchmentUIColor.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
        )
    }

    private func assertSizes(in webView: WKWebView, percent: Int) async throws {
        let base = 16.0 * Double(percent) / 100.0
        let expected: [(String, Double)] = [
            ("paragraph", base),
            ("subheading", base),
            ("headingBold", base),
            ("plainCell", base),
            ("fnNum", base),
            ("nextLink", base * 0.8125),
            ("prevLink", base * 0.8125),
            ("crumb", base * 0.625),
            ("fnText", base * 0.625),
            ("bannerTitle", base * 1.125),
            ("bannerSub", base * 0.625),
        ]

        for (id, expectedPx) in expected {
            let actual = try await fontSizePx(webView, id: id)
            XCTAssertEqual(actual, expectedPx, accuracy: 0.5, "Element #\(id) at \(percent)%")
        }

        let supPx = try await fontSizePx(webView, id: "supLink")
        XCTAssertLessThan(supPx, base * 0.8125, "Superscript should stay smaller than size=2 at \(percent)%")
        XCTAssertGreaterThan(supPx, base * 0.4, "Superscript should stay legible at \(percent)%")
    }

    private func fontSizePx(_ webView: WKWebView, id: String) async throws -> Double {
        let value = try await webView.evaluateJavaScript(
            "parseFloat(getComputedStyle(document.getElementById('\(id)')).fontSize)"
        )
        return try XCTUnwrap(value as? Double)
    }

    private func evalString(_ webView: WKWebView, _ js: String) async throws -> String {
        let value = try await webView.evaluateJavaScript(js)
        return try XCTUnwrap(value as? String)
    }
}
