import SwiftUI
import UIKit

// Colors from Docs/03_DESIGN_SYSTEM.md §1.
//
// Defined in code (not in the asset catalog) so they can't collide with Xcode's
// generated asset symbols, and so contrast fixes live next to their reasoning.
// Views use only the semantic tokens below — never the raw palette.

/// Raw brand palette. Do not use in views.
nonisolated enum OrbitPalette {
    static let orbitInk: UInt32 = 0x111F2B
    static let inkRaised: UInt32 = 0x1B2B39
    static let inkRaised2: UInt32 = 0x233545
    static let solarLime: UInt32 = 0xC4F36B
    static let cloud: UInt32 = 0xF7F8F5
    static let cloudDeep: UInt32 = 0xEEF0EB
    static let pureWhite: UInt32 = 0xFFFFFF
    static let mutedSlate: UInt32 = 0x788791
    static let orbitBlue: UInt32 = 0x648EB5
    static let softViolet: UInt32 = 0xA99BE2
    static let positive: UInt32 = 0x258463
    static let critical: UInt32 = 0xD65E61

    // Text-safe variants (contrast-checked, see 03 §1.2)
    static let slateText: UInt32 = 0x5F6E78      // 5.27 on white
    static let slateTextDark: UInt32 = 0x9AA7B0  // 6.80 on ink
    static let blueText: UInt32 = 0x3F6B93       // 5.62 on white
    static let criticalText: UInt32 = 0xB8474A   // 5.20 on white
    static let positiveDark: UInt32 = 0x4FBF8F   // 7.32 on ink
    static let criticalDark: UInt32 = 0xF08A8C   // 6.95 on ink
}

extension UIColor {
    nonisolated convenience init(rgb: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: alpha
        )
    }
}

extension Color {
    /// A color that follows the current light/dark appearance.
    nonisolated static func orbitDynamic(
        light: UInt32, lightAlpha: CGFloat = 1,
        dark: UInt32, darkAlpha: CGFloat = 1
    ) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(rgb: dark, alpha: darkAlpha)
                : UIColor(rgb: light, alpha: lightAlpha)
        })
    }

    nonisolated static func orbitFixed(_ rgb: UInt32, alpha: CGFloat = 1) -> Color {
        Color(uiColor: UIColor(rgb: rgb, alpha: alpha))
    }
}

// MARK: - Semantic tokens

extension ShapeStyle where Self == Color {
    // Surfaces
    static var orbitBackground: Color { .orbitDynamic(light: OrbitPalette.cloud, dark: OrbitPalette.orbitInk) }
    static var orbitSurface: Color { .orbitDynamic(light: OrbitPalette.pureWhite, dark: OrbitPalette.inkRaised) }
    static var orbitSurfaceSecondary: Color { .orbitDynamic(light: OrbitPalette.cloudDeep, dark: OrbitPalette.inkRaised2) }

    // Text
    static var orbitTextPrimary: Color { .orbitDynamic(light: OrbitPalette.orbitInk, dark: OrbitPalette.cloud) }
    static var orbitTextSecondary: Color { .orbitDynamic(light: OrbitPalette.slateText, dark: OrbitPalette.slateTextDark) }
    /// Text on a lime surface — always ink.
    static var orbitTextOnAccent: Color { .orbitFixed(OrbitPalette.orbitInk) }

    // Accent
    static var orbitAccent: Color { .orbitFixed(OrbitPalette.solarLime) }
    static var orbitAccentSubtle: Color {
        .orbitDynamic(light: OrbitPalette.solarLime, lightAlpha: 0.24, dark: OrbitPalette.solarLime, darkAlpha: 0.16)
    }

    // Lines & links
    static var orbitSeparator: Color {
        .orbitDynamic(light: OrbitPalette.orbitInk, lightAlpha: 0.08, dark: OrbitPalette.cloud, darkAlpha: 0.10)
    }
    static var orbitLink: Color { .orbitDynamic(light: OrbitPalette.blueText, dark: OrbitPalette.orbitBlue) }

    // Status
    static var orbitPositive: Color { .orbitDynamic(light: OrbitPalette.positive, dark: OrbitPalette.positiveDark) }
    static var orbitCritical: Color { .orbitDynamic(light: OrbitPalette.criticalText, dark: OrbitPalette.criticalDark) }
    static var orbitCriticalBackground: Color {
        .orbitDynamic(light: OrbitPalette.critical, lightAlpha: 0.12, dark: OrbitPalette.critical, darkAlpha: 0.20)
    }
    static var orbitWarningBackground: Color {
        .orbitDynamic(light: OrbitPalette.solarLime, lightAlpha: 0.30, dark: OrbitPalette.solarLime, darkAlpha: 0.14)
    }

    // Charts
    static var orbitChart1: Color { .orbitDynamic(light: OrbitPalette.orbitInk, dark: OrbitPalette.solarLime) }
    static var orbitChart2: Color { .orbitFixed(OrbitPalette.orbitBlue) }
    static var orbitChart3: Color { .orbitFixed(OrbitPalette.softViolet) }
    static var orbitChart4: Color { .orbitFixed(OrbitPalette.mutedSlate) }
}

/// The dark "stage" used for the Hero card and every illustration, in both themes.
/// Text on it is always light (cloud on ink: 15.70).
enum OrbitStage {
    static let background: Color = .orbitFixed(OrbitPalette.orbitInk)
    static let raised: Color = .orbitFixed(OrbitPalette.inkRaised)
    static let textPrimary: Color = .orbitFixed(OrbitPalette.cloud)
    static let textSecondary: Color = .orbitFixed(OrbitPalette.slateTextDark)
    static let accent: Color = .orbitFixed(OrbitPalette.solarLime)
    static let critical: Color = .orbitFixed(OrbitPalette.criticalDark)
    static let line: Color = .orbitFixed(OrbitPalette.cloud, alpha: 0.12)
}
