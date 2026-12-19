---
name: iphone-duo
description: Adapt Columna layouts, bars, sheets, and screenshots for iPhone Duo. Use when changing UI, navigation, sheets, or verifying on the Duo simulator.
---

# iPhone Duo

Official Apple documentation:

- [Preparing your app for iPhone Duo](https://developer.apple.com/documentation/technologyoverviews/preparing-your-app-for-iphone-duo)
- [Prepare your app for iPhone Duo](https://developer.apple.com/iphone-duo/prepare/)
- [Get Ready for iPhone Duo](https://developer.apple.com/iphone-duo/)
- Tech Talk: [Prepare your app for iPhone Duo](https://developer.apple.com/videos/play/tech-talks/111461/)

## Best practices learned in this repo

- Build with the iOS 27.1 SDK or later so the app fills the display and bars can sit vertically.
- Prefer `NavigationStack`, `TabView`, and system toolbars. Custom bars do not move into Duo’s vertical column.
- Read `@Environment(\.toolbarVerticalEdge)` on iOS 27.1+. `nil` means bars are horizontal.
- Outer/folded display and inner landscape use vertical bars. Inner portrait keeps horizontal bars.
- Keep foreground content inside the safe area. Extend parchment behind the vertical bar with `ignoresSafeArea`.
- Size from the container and size classes. Do not use `UIScreen.main`, device orientation, or hardcoded phone widths.
- Sheets on Duo poses with a vertical bar should use `columnaSheetDetents` (full height) and `SheetDismissToolbarItem` / `preferVerticalBar()`.
- Toolbar items that should appear in the vertical bar need an icon. Title-only items stay out of that column.
- Watch reserved regions (the fold and cameras) on custom layouts. Lists and navigation stacks already adapt.
- Test closed, open, and compact-height poses, plus light and dark mode.

## Screenshot sizes

- Outer display: **1398×2034**
- Inner display: **2007×2853**
