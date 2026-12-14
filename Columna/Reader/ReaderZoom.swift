import SwiftUI

enum ReaderZoom {
    static let defaultValue = 0.5
    static let range: ClosedRange<Double> = 0...1
    static let step = 0.05

    private static let smallestTextPercent = 150.0
    private static let largestTextPercent = 450.0

    static func clamp(_ value: Double) -> Double {
        min(max(value, range.lowerBound), range.upperBound)
    }

    static func textSizePercent(for size: Double) -> Int {
        let t = clamp(size)
        return Int((smallestTextPercent + (largestTextPercent - smallestTextPercent) * t).rounded())
    }

    static func pointSize(for size: Double, base: CGFloat = 21) -> CGFloat {
        let percent = Double(textSizePercent(for: size))
        let midpoint = Double(textSizePercent(for: defaultValue))
        return base * CGFloat(percent / midpoint)
    }

    static func textSizeScript(percent: Int) -> String {
        let css = [
            "html { -webkit-text-size-adjust: none !important; text-size-adjust: none !important; font-size: \(percent)% !important; }",
            "table { font-size: inherit; }",
            "font[size=\"1\"], font[size=\"0\"], font[size=\"-2\"], font[size=\"-3\"] { font-size: 0.625rem !important; }",
            "font[size=\"2\"], font[size=\"-1\"] { font-size: 0.8125rem !important; }",
            "font[size=\"3\"], font[size=\"+0\"], font[size=\"-0\"] { font-size: 1rem !important; }",
            "font[size=\"4\"], font[size=\"+1\"] { font-size: 1.125rem !important; }",
            "font[size=\"5\"], font[size=\"+2\"] { font-size: 1.5rem !important; }",
            "font[size=\"6\"], font[size=\"+3\"] { font-size: 2rem !important; }",
            "font[size=\"7\"], font[size=\"+4\"] { font-size: 3rem !important; }",
        ].joined(separator: " ")
        return """
        (function () {
          var css = '\(css)';
          var style = document.getElementById('columna-text-size');
          if (!style) {
            style = document.createElement('style');
            style.id = 'columna-text-size';
            var parent = document.head || document.documentElement;
            if (!parent) { return; }
            parent.appendChild(style);
          }
          style.textContent = css;
        })();
        """
    }
}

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
