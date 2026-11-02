import SwiftUI

/// Type scale from Docs/03_DESIGN_SYSTEM.md §2.
///
/// Sizes are the composition baseline; every style scales with Dynamic Type
/// relative to the matching system text style.
enum OrbitTextStyle: CaseIterable {
    case hero
    case screenTitle
    case sectionTitle
    case body
    case secondary
    case caption
    case button

    var baseSize: CGFloat {
        switch self {
        case .hero: 38
        case .screenTitle: 30
        case .sectionTitle: 21
        case .body: 16
        case .secondary: 14
        case .caption: 12
        case .button: 16
        }
    }

    var weight: Font.Weight {
        switch self {
        case .hero, .sectionTitle, .button: .semibold
        case .screenTitle: .bold
        case .caption: .medium
        case .body, .secondary: .regular
        }
    }

    var design: Font.Design {
        self == .hero ? .rounded : .default
    }

    var relativeTo: Font.TextStyle {
        switch self {
        case .hero: .largeTitle
        case .screenTitle: .title
        case .sectionTitle: .title3
        case .body, .button: .body
        case .secondary: .subheadline
        case .caption: .caption
        }
    }
}

private struct OrbitFontModifier: ViewModifier {
    let style: OrbitTextStyle
    let weight: Font.Weight?
    @ScaledMetric private var size: CGFloat

    init(style: OrbitTextStyle, weight: Font.Weight?) {
        self.style = style
        self.weight = weight
        _size = ScaledMetric(wrappedValue: style.baseSize, relativeTo: style.relativeTo)
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight ?? style.weight, design: style.design))
    }
}

extension View {
    /// Applies an Orbita text style that scales with Dynamic Type.
    /// `weight` overrides the style's default weight.
    func orbitFont(_ style: OrbitTextStyle, weight: Font.Weight? = nil) -> some View {
        modifier(OrbitFontModifier(style: style, weight: weight))
    }
}
