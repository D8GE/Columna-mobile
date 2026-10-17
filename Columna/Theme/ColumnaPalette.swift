//
//  ColumnaPalette.swift
//  Columna
//

import SwiftUI
import UIKit

enum ColumnaPalette {
    /// Light-mode page colors, fixed so a reading surface can stay light in Dark Mode.
    static let parchmentLight = Color(uiColor: Light.parchment)
    static let inkLight = Color(uiColor: Light.ink)

    // Shared chrome — follows the app appearance toggle
    static let parchment = Color(uiColor: .columnaAdaptive(
        light: Light.parchment,
        dark: UIColor(red: 0.12, green: 0.10, blue: 0.08, alpha: 1)
    ))
    static let parchmentDeep = Color(uiColor: .columnaAdaptive(
        light: UIColor(red: 0.93, green: 0.88, blue: 0.78, alpha: 1),
        dark: UIColor(red: 0.18, green: 0.15, blue: 0.12, alpha: 1)
    ))
    static let surface = Color(uiColor: .columnaAdaptive(
        light: UIColor(red: 1, green: 1, blue: 1, alpha: 0.72),
        dark: UIColor(red: 0.20, green: 0.17, blue: 0.14, alpha: 0.92)
    ))
    static let ink = Color(uiColor: .columnaAdaptive(
        light: Light.ink,
        dark: UIColor(red: 0.94, green: 0.91, blue: 0.86, alpha: 1)
    ))
    static let inkMuted = Color(uiColor: .columnaAdaptive(
        light: UIColor(red: 0.45, green: 0.38, blue: 0.32, alpha: 1),
        dark: UIColor(red: 0.72, green: 0.66, blue: 0.58, alpha: 1)
    ))
    static let stone = Color(uiColor: .columnaAdaptive(
        light: UIColor(red: 0.78, green: 0.70, blue: 0.58, alpha: 1),
        dark: UIColor(red: 0.38, green: 0.32, blue: 0.26, alpha: 1)
    ))
    /// Opaque stand-in for stone at 35% over parchment (locked Journey nodes).
    static let stoneMuted = Color(uiColor: .columnaAdaptive(
        light: UIColor(red: 0.90, green: 0.86, blue: 0.78, alpha: 1),
        dark: UIColor(red: 0.21, green: 0.18, blue: 0.14, alpha: 1)
    ))
    /// Darker lip under locked Journey nodes, the same step the bronze pills use.
    static let stoneEdge = Color(uiColor: .columnaAdaptive(
        light: UIColor(red: 0.74, green: 0.66, blue: 0.54, alpha: 1),
        dark: UIColor(red: 0.14, green: 0.12, blue: 0.10, alpha: 1)
    ))
    /// Opaque stand-in for inkMuted at 35% over stoneMuted (locked Journey stars).
    static let inkOnStoneMuted = Color(uiColor: .columnaAdaptive(
        light: UIColor(red: 0.74, green: 0.69, blue: 0.62, alpha: 1),
        dark: UIColor(red: 0.39, green: 0.35, blue: 0.30, alpha: 1)
    ))
    static let column = Color(uiColor: .columnaAdaptive(
        light: UIColor(red: 0.55, green: 0.42, blue: 0.28, alpha: 1),
        dark: UIColor(red: 0.78, green: 0.64, blue: 0.46, alpha: 1)
    ))
    static let path = Color(uiColor: .columnaAdaptive(
        light: UIColor(red: 0.82, green: 0.72, blue: 0.55, alpha: 1),
        dark: UIColor(red: 0.42, green: 0.35, blue: 0.26, alpha: 1)
    ))
    static let completed = Color(uiColor: .columnaAdaptive(
        light: UIColor(red: 0.36, green: 0.52, blue: 0.38, alpha: 1),
        dark: UIColor(red: 0.48, green: 0.66, blue: 0.50, alpha: 1)
    ))

    // Journey path — parchment field, column / bronze accents (not Duo pink)
    static let bronze = Color(red: 0.78, green: 0.58, blue: 0.32)
    static let bronzeDeep = Color(red: 0.62, green: 0.42, blue: 0.20)
    /// Darker lip under bronze chrome so pills read as physical buttons.
    static let bronzeEdge = Color(red: 0.46, green: 0.28, blue: 0.12)
    static let journeyHeader = Color(red: 0.82, green: 0.72, blue: 0.52)
    /// Cream that stays light in Dark Mode so type on bronze stays readable.
    static let onBronze = Color(red: 0.98, green: 0.95, blue: 0.88)
}

private enum Light {
    static let parchment = UIColor(red: 0.97, green: 0.94, blue: 0.88, alpha: 1)
    static let ink = UIColor(red: 0.22, green: 0.18, blue: 0.14, alpha: 1)
}

private extension UIColor {
    static func columnaAdaptive(light: UIColor, dark: UIColor) -> UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        }
    }
}
