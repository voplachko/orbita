import SwiftUI

/// Buttons from Docs/03_DESIGN_SYSTEM.md §5.
///
/// Usage: `Button("Продолжить") { … }.buttonStyle(.orbit(.primary))`
struct OrbitButtonStyle: ButtonStyle {
    enum Kind {
        /// Lime fill, ink text. At most one per screen.
        case primary
        /// Neutral fill.
        case secondary
        /// Text only, link color.
        case ghost
        /// Text only, critical color.
        case destructive
    }

    let kind: Kind
    var fullWidth = true

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .orbitFont(.button)
            .multilineTextAlignment(.center)
            .foregroundStyle(foreground)
            .padding(.horizontal, OrbitSpacing.l)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: kind.isFilled ? OrbitSize.buttonHeight : OrbitSize.minTapTarget)
            .background {
                if kind.isFilled {
                    RoundedRectangle(cornerRadius: OrbitRadius.field, style: .continuous)
                        .fill(background)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: OrbitRadius.field, style: .continuous))
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(OrbitMotion.quick.animation(reduceMotion: reduceMotion), value: configuration.isPressed)
    }

    private var foreground: Color {
        switch kind {
        case .primary: .orbitTextOnAccent
        case .secondary: .orbitTextPrimary
        case .ghost: .orbitLink
        case .destructive: .orbitCritical
        }
    }

    private var background: Color {
        switch kind {
        case .primary: .orbitAccent
        case .secondary: .orbitSurfaceSecondary
        case .ghost, .destructive: .clear
        }
    }
}

private extension OrbitButtonStyle.Kind {
    var isFilled: Bool { self == .primary || self == .secondary }
}

extension ButtonStyle where Self == OrbitButtonStyle {
    static func orbit(_ kind: OrbitButtonStyle.Kind, fullWidth: Bool = true) -> OrbitButtonStyle {
        OrbitButtonStyle(kind: kind, fullWidth: fullWidth)
    }
}

#Preview("Buttons") {
    VStack(spacing: 12) {
        Button("Создать цель") {}.buttonStyle(.orbit(.primary))
        Button("Перевести") {}.buttonStyle(.orbit(.secondary))
        Button("Подробнее") {}.buttonStyle(.orbit(.ghost))
        Button("Удалить") {}.buttonStyle(.orbit(.destructive))
        Button("Недоступно") {}.buttonStyle(.orbit(.primary)).disabled(true)
    }
    .padding()
    .background(.orbitBackground)
}
