import SwiftUI
import UIKit

extension View {
    func appearancePreference(isDarkMode: Bool) -> some View {
        preferredColorScheme(isDarkMode ? .dark : .light)
            .background {
                WindowColorSchemeSync(isDarkMode: isDarkMode)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}

private struct WindowColorSchemeSync: UIViewRepresentable {
    var isDarkMode: Bool

    func makeUIView(context: Context) -> WindowColorSchemeView {
        let view = WindowColorSchemeView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.isDarkMode = isDarkMode
        return view
    }

    func updateUIView(_ uiView: WindowColorSchemeView, context: Context) {
        uiView.isDarkMode = isDarkMode
    }
}

private final class WindowColorSchemeView: UIView {
    var isDarkMode = false {
        didSet {
            guard oldValue != isDarkMode else { return }
            apply()
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        apply()
    }

    private func apply() {
        let style: UIUserInterfaceStyle = isDarkMode ? .dark : .light
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        if scenes.isEmpty {
            window?.overrideUserInterfaceStyle = style
            return
        }
        for scene in scenes {
            for window in scene.windows {
                window.overrideUserInterfaceStyle = style
            }
        }
    }
}
