//
//  ReaderZoom.swift
//  Columna
//
//  How large vatican.va's type should render inside the in-app reader.
//  Stored in SwiftData; every CatechismWebView reads the same row.
//

import SwiftUI

enum ReaderZoom {
    /// Slider position: 0 is smallest type, 1 is largest.
    /// 0.5 is the middle of the track (labeled Comfortable) and the default.
    /// Positions below it stay available.
    static let defaultValue = 0.5
    static let range: ClosedRange<Double> = 0...1
    static let step = 0.05

    /// Text scale applied through `-webkit-text-size-adjust`. vatican.va's
    /// archive pages have no viewport meta, so WebKit lays them out at desktop
    /// width and shrinks them to fit; `WKWebView.pageZoom` changes that layout
    /// width and re-fits the viewport, which renders differently on a fresh
    /// load than on a live change. Text-size-adjust only scales the type, so
    /// the preview and every later reader page look the same.
    /// 100% is the raw desktop rendering; WebKit's own autosizing lands near 150%.
    /// The slider maps 0…1 onto this band, so the low, the default midpoint, and
    /// the peak all sit above that raw size.
    private static let smallestTextPercent = 150.0
    private static let largestTextPercent = 450.0

    static func clamp(_ value: Double) -> Double {
        min(max(value, range.lowerBound), range.upperBound)
    }

    static func textSizePercent(for size: Double) -> Int {
        let t = clamp(size)
        return Int((smallestTextPercent + (largestTextPercent - smallestTextPercent) * t).rounded())
    }

    /// Native passage size on the same slider as `textSizePercent`.
    /// Comfortable (the default midpoint) is `base` points. The ends use that
    /// size scaled by the same ratio as the web text adjustment.
    static func pointSize(for size: Double, base: CGFloat = 21) -> CGFloat {
        let percent = Double(textSizePercent(for: size))
        let midpoint = Double(textSizePercent(for: defaultValue))
        return base * CGFloat(percent / midpoint)
    }

    /// JavaScript that applies the given text scale to the current document.
    /// Safe to run at document start (only `documentElement` is needed) and
    /// again at any later point.
    static func textSizeScript(percent: Int) -> String {
        """
        (function () {
          var root = document.documentElement;
          if (!root) { return; }
          root.style.setProperty('-webkit-text-size-adjust', '\(percent)%', 'important');
        })();
        """
    }
}

/// Small-A / slider / large-A. Used in onboarding and Settings so the
/// live preview and the later adjustment stay the same control.
struct ReadingSizeControl: View {
    @Binding var zoom: Double
    var playsTapSound = false

    var body: some View {
        HStack(spacing: 14) {
            Button {
                nudge(-ReaderZoom.step * 2)
            } label: {
                Text("A")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.ink)
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Smaller text")

            Slider(value: $zoom, in: ReaderZoom.range, step: ReaderZoom.step)
                .tint(ColumnaPalette.bronze)
                .accessibilityLabel("Reading size")
                .accessibilityValue("\(Int((zoom * 100).rounded())) percent of maximum")

            Button {
                nudge(ReaderZoom.step * 2)
            } label: {
                Text("A")
                    .font(.title.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.ink)
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Larger text")
        }
        .sensoryFeedback(.selection, trigger: zoom)
    }

    private func nudge(_ delta: Double) {
        if playsTapSound {
            ColumnaSound.tap.play()
        }
        zoom = ReaderZoom.clamp((zoom + delta).rounded(toNearest: ReaderZoom.step))
    }
}

private extension Double {
    func rounded(toNearest step: Double) -> Double {
        (self / step).rounded() * step
    }
}
