import SwiftUI
import UIKit

enum ColumnaSymbol {
    static var pillars: String {
        UIImage(systemName: "building.classical.columns.fill") != nil
            ? "building.classical.columns.fill"
            : "building.columns.fill"
    }
}

struct PathScrollRequest: Equatable {
    var offset: CGFloat
    var generation: Int = 0
    var animates: Bool = true
}

private struct PrefersVerticalSheetChromeKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True when the active window pose uses iPhone Duo's native vertical bar
    /// (`toolbarVerticalEdge != nil` on iOS 27.1+). Propagated from the root
    /// view so modal sheets know before resolving detents whether to present
    /// full-height and host their toolbar items in the vertical bar.
    var prefersVerticalSheetChrome: Bool {
        get { self[PrefersVerticalSheetChromeKey.self] }
        set { self[PrefersVerticalSheetChromeKey.self] = newValue }
    }
}

struct SheetDismissToolbarItem: ToolbarContent {
    @Environment(\.prefersVerticalSheetChrome) private var prefersVerticalSheetChrome

    let title: String
    let placement: ToolbarItemPlacement
    let action: () -> Void

    init(
        _ title: String = "Done",
        placement: ToolbarItemPlacement = .topBarLeading,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.placement = placement
        self.action = action
    }

    var body: some ToolbarContent {
        if #available(iOS 27.1, *), prefersVerticalSheetChrome {
            ToolbarItem(placement: .cancellationAction) {
                Button(role: .close, action: action)
            }
            .axisBehavior(.verticalPreferred)
        } else {
            ToolbarItem(placement: placement) {
                Button(title, action: action)
            }
        }
    }
}

extension ToolbarContent {
    @ToolbarContentBuilder
    func preferVerticalBar() -> some ToolbarContent {
        if #available(iOS 27.1, *) {
            axisBehavior(.verticalPreferred)
        } else {
            self
        }
    }
}

extension View {
    @ViewBuilder
    func propagateVerticalBarEnvironment() -> some View {
        if #available(iOS 27.1, *) {
            modifier(VerticalBarEnvironmentPropagator())
        } else {
            self
        }
    }

    /// On iPhone Duo poses with a vertical bar, sheets present at `.large`
    /// detent so the native vertical bar hosts their toolbar items. On other
    /// devices, keeps the requested detents.
    func columnaSheetDetents(_ detents: Set<PresentationDetent>) -> some View {
        modifier(ColumnaSheetDetentsModifier(detents: detents))
    }

    /// Paints the tab bar with parchment so iPhone Duo’s vertical bar column
    /// matches the rest of the chrome (Apple: `toolbarBackground(_:for:)`).
    /// Do not tint `.navigationBar` — a custom nav background replaces Liquid
    /// Glass and the soft scroll-edge fade, clipping content under the top bar.
    func columnaBarChrome() -> some View {
        toolbarBackground(ColumnaPalette.parchment, for: .tabBar)
    }

    @ViewBuilder
    func softTopScrollEdge() -> some View {
        if #available(iOS 26, *) {
            scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            self
        }
    }

    @ViewBuilder
    func pinnedTopBar<Bar: View>(
        spacing: CGFloat = 0,
        @ViewBuilder content: () -> Bar
    ) -> some View {
        if #available(iOS 26, *) {
            safeAreaBar(edge: .top, spacing: spacing, content: content)
        } else {
            safeAreaInset(edge: .top, spacing: spacing, content: content)
        }
    }

    @ViewBuilder
    func zoomTransitionSource<ID: Hashable>(id: ID, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18, *) {
            matchedTransitionSource(id: id, in: namespace)
        } else {
            self
        }
    }

    @ViewBuilder
    func zoomNavigationTransition<ID: Hashable>(sourceID: ID, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18, *) {
            navigationTransition(.zoom(sourceID: sourceID, in: namespace))
        } else {
            self
        }
    }

    @ViewBuilder
    func modernRestingOffset(_ request: PathScrollRequest) -> some View {
        if #available(iOS 18, *) {
            modifier(ModernRestingScrollModifier(request: request))
        } else {
            self
        }
    }

    @ViewBuilder
    func legacyRestingOffset(_ request: PathScrollRequest) -> some View {
        if #available(iOS 18, *) {
            self
        } else {
            background {
                LegacyScrollOffsetApplier(request: request)
                    .frame(width: 0, height: 0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}

@available(iOS 27.1, *)
private struct VerticalBarEnvironmentPropagator: ViewModifier {
    @Environment(\.toolbarVerticalEdge) private var toolbarVerticalEdge

    func body(content: Content) -> some View {
        content.environment(\.prefersVerticalSheetChrome, toolbarVerticalEdge != nil)
    }
}

private struct ColumnaSheetDetentsModifier: ViewModifier {
    @Environment(\.prefersVerticalSheetChrome) private var prefersVerticalSheetChrome
    let detents: Set<PresentationDetent>

    func body(content: Content) -> some View {
        if prefersVerticalSheetChrome {
            content.presentationDetents([.large])
        } else {
            content.presentationDetents(detents)
        }
    }
}

@available(iOS 18, *)
private struct ModernRestingScrollModifier: ViewModifier {
    var request: PathScrollRequest
    @State private var position: ScrollPosition
    @State private var seenGeneration: Int

    init(request: PathScrollRequest) {
        self.request = request
        _position = State(initialValue: ScrollPosition(y: request.offset))
        _seenGeneration = State(initialValue: request.generation)
    }

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onChange(of: request.generation) { _, generation in
                guard generation != seenGeneration else { return }
                seenGeneration = generation
                guard request.animates else {
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) {
                        position.scrollTo(y: request.offset)
                    }
                    return
                }
                withAnimation(.snappy(duration: 0.5)) {
                    position.scrollTo(y: request.offset)
                }
            }
    }
}

private struct LegacyScrollOffsetApplier: UIViewRepresentable {
    var request: PathScrollRequest

    func makeUIView(context: Context) -> Anchor {
        let view = Anchor()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.isAccessibilityElement = false
        return view
    }

    func updateUIView(_ uiView: Anchor, context: Context) {
        uiView.note(request)
        DispatchQueue.main.async {
            uiView.applyIfReady()
        }
    }

    final class Anchor: UIView {
        private var offset: CGFloat = 0
        private var generation = 0
        private var animates = true
        private var appliedGeneration: Int?
        private var hasApplied = false

        func note(_ request: PathScrollRequest) {
            offset = request.offset
            animates = request.animates
            if generation != request.generation {
                generation = request.generation
                appliedGeneration = nil
            }
            applyIfReady()
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            applyIfReady()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            applyIfReady()
        }

        fileprivate func applyIfReady() {
            guard appliedGeneration != generation else { return }
            guard let scrollView = enclosingScrollView else { return }

            let inset = scrollView.adjustedContentInset
            let visibleHeight = scrollView.bounds.height - inset.top - inset.bottom
            guard visibleHeight > 1 else { return }

            let maxOffset = max(0, scrollView.contentSize.height - visibleHeight)
            let contentReady = scrollView.contentSize.height > visibleHeight + 1 || offset < 1
            guard contentReady else { return }

            let targetY = min(max(0, offset), maxOffset)
            let animated = hasApplied && animates
            appliedGeneration = generation
            hasApplied = true
            let point = CGPoint(x: scrollView.contentOffset.x, y: targetY)
            if animated {
                UIView.animate(
                    withDuration: 0.5,
                    delay: 0,
                    usingSpringWithDamping: 0.86,
                    initialSpringVelocity: 0.2,
                    options: [.allowUserInteraction, .beginFromCurrentState]
                ) {
                    scrollView.contentOffset = point
                }
            } else {
                scrollView.setContentOffset(point, animated: false)
            }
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
