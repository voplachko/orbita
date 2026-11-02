import SwiftUI

/// Motion tokens, Docs/03_DESIGN_SYSTEM.md §7.
/// Every token degrades to a short crossfade when Reduce Motion is on.
enum OrbitMotion {
    case quick
    case standard
    case emphasis

    func animation(reduceMotion: Bool) -> Animation {
        if reduceMotion { return .easeInOut(duration: 0.2) }
        switch self {
        case .quick: return .snappy(duration: 0.18)
        case .standard: return .smooth(duration: 0.25)
        case .emphasis: return .spring(duration: 0.35, bounce: 0.15)
        }
    }

    /// Insertion/removal transition that respects Reduce Motion.
    static func transition(reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96))
    }
}

private struct OrbitAnimationModifier<Value: Equatable>: ViewModifier {
    let motion: OrbitMotion
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(motion.animation(reduceMotion: reduceMotion), value: value)
    }
}

extension View {
    func orbitAnimation<Value: Equatable>(_ motion: OrbitMotion, value: Value) -> some View {
        modifier(OrbitAnimationModifier(motion: motion, value: value))
    }
}
