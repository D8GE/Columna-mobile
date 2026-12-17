import SwiftUI
import UIKit

/// Mirrors `ColumnaPalette` from the main app so the Home Screen widget
/// matches Columna's warm parchment, bronze, and stone theme in both Light and Dark Mode.
enum ColumnaWidgetPalette {
    static let parchment = Color(uiColor: .columnaWidgetAdaptive(
        light: UIColor(red: 0.97, green: 0.94, blue: 0.88, alpha: 1),
        dark: UIColor(red: 0.12, green: 0.10, blue: 0.08, alpha: 1)
    ))
    static let parchmentDeep = Color(uiColor: .columnaWidgetAdaptive(
        light: UIColor(red: 0.93, green: 0.88, blue: 0.78, alpha: 1),
        dark: UIColor(red: 0.18, green: 0.15, blue: 0.12, alpha: 1)
    ))
    static let surface = Color(uiColor: .columnaWidgetAdaptive(
        light: UIColor(red: 1, green: 1, blue: 1, alpha: 0.72),
        dark: UIColor(red: 0.20, green: 0.17, blue: 0.14, alpha: 0.92)
    ))
    static let ink = Color(uiColor: .columnaWidgetAdaptive(
        light: UIColor(red: 0.22, green: 0.18, blue: 0.14, alpha: 1),
        dark: UIColor(red: 0.94, green: 0.91, blue: 0.86, alpha: 1)
    ))
    static let inkMuted = Color(uiColor: .columnaWidgetAdaptive(
        light: UIColor(red: 0.45, green: 0.38, blue: 0.32, alpha: 1),
        dark: UIColor(red: 0.72, green: 0.66, blue: 0.58, alpha: 1)
    ))
    static let stone = Color(uiColor: .columnaWidgetAdaptive(
        light: UIColor(red: 0.78, green: 0.70, blue: 0.58, alpha: 1),
        dark: UIColor(red: 0.38, green: 0.32, blue: 0.26, alpha: 1)
    ))
    static let completed = Color(uiColor: .columnaWidgetAdaptive(
        light: UIColor(red: 0.36, green: 0.52, blue: 0.38, alpha: 1),
        dark: UIColor(red: 0.48, green: 0.66, blue: 0.50, alpha: 1)
    ))

    static let bronze = Color(red: 0.78, green: 0.58, blue: 0.32)
    static let bronzeDeep = Color(red: 0.62, green: 0.42, blue: 0.20)
    static let onBronze = Color(red: 0.98, green: 0.95, blue: 0.88)
}

private extension UIColor {
    static func columnaWidgetAdaptive(light: UIColor, dark: UIColor) -> UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        }
    }
}
