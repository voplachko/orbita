import SwiftUI

/// Spacing scale, Docs/03_DESIGN_SYSTEM.md §3.
enum OrbitSpacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let s: CGFloat = 12
    static let m: CGFloat = 16
    static let l: CGFloat = 24
    static let xl: CGFloat = 32
    static let xxl: CGFloat = 48

    /// Horizontal screen padding.
    static let screen: CGFloat = 20
}

enum OrbitRadius {
    static let field: CGFloat = 12
    static let card: CGFloat = 20
    static let container: CGFloat = 28
}

enum OrbitSize {
    static let buttonHeight: CGFloat = 56
    static let minTapTarget: CGFloat = 44
}

extension View {
    /// A card surface: continuous corners, soft shadow in light mode,
    /// a hairline instead of the shadow when Increase Contrast is on.
    func orbitCard(radius: CGFloat = OrbitRadius.card, padding: CGFloat = OrbitSpacing.m) -> some View {
        modifier(OrbitCardModifier(radius: radius, padding: padding))
    }
}

private struct OrbitCardModifier: ViewModifier {
    let radius: CGFloat
    let padding: CGFloat
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .padding(padding)
            .background(.orbitSurface, in: shape)
            .overlay {
                if contrast == .increased || colorScheme == .dark {
                    shape.strokeBorder(.orbitSeparator, lineWidth: 1)
                }
            }
            .shadow(
                color: (colorScheme == .light && contrast != .increased) ? Color.black.opacity(0.06) : .clear,
                radius: 12, x: 0, y: 8
            )
    }
}
