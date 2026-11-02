import SwiftUI

/// The animated splash that takes over from the static launch storyboard
/// (Docs/08_LAUNCH_AND_SPLASH.md). Its first frame is pixel-identical to the
/// launch screen, so the handoff is invisible. Then, in ~1.2 s:
///
///  1. «Орбита» (0.10–0.60 s): a lime orbit draws around the mark, a satellite rides it, haptic hum swells.
///  2. «Вдох» (0.60–0.72 s): the mark contracts slightly — anticipation.
///  3. «Раскрытие» (0.72–1.20 s): strong haptic; the mark bursts outward while a circular
///     window opens in the background and reveals the app underneath (Twitter-style mask reveal).
///  4. «Щелчок» (0.95 s): light haptic as the app settles.
///
/// Reduce Motion: a short crossfade with one soft tap. Haptics can be turned off in Профиль.
struct SplashView: View {
    /// Called when the reveal starts — the app underneath begins its settle animation.
    var onReveal: () -> Void = {}
    /// Called when the splash can be removed.
    let onFinish: () -> Void
    var hapticsEnabled = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var started = false
    @State private var haptics = SplashHaptics()

    /// Matches `LaunchBackground` in the asset catalog and LaunchScreen.storyboard.
    static let background = Color.orbitFixed(0x0F212F)
    /// Matches the launch storyboard image view: 160 × 160 pt, centered in the safe area.
    static let markSize: CGFloat = 160
    static let duration = 1.2

    var body: some View {
        Group {
            if reduceMotion {
                reducedMotionSplash
            } else {
                cinematicSplash
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(!started || reduceMotion)
        .onAppear {
            if hapticsEnabled { haptics.prepare() }
        }
        .task { await run() }
        .onDisappear { haptics.stop() }
    }

    // MARK: Cinematic

    private var cinematicSplash: some View {
        KeyframeAnimator(initialValue: SplashFrame(), trigger: started) { frame in
            GeometryReader { proxy in
                let diagonal = hypot(proxy.size.width, proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom)
                ZStack {
                    // Background with a growing circular window onto the app.
                    Self.background
                        .mask {
                            Rectangle()
                                .overlay {
                                    Circle()
                                        .frame(width: frame.window * diagonal * 1.15, height: frame.window * diagonal * 1.15)
                                        .blendMode(.destinationOut)
                                }
                                .compositingGroup()
                        }
                        .ignoresSafeArea()

                    // Glow behind the mark at the burst.
                    Circle()
                        .fill(OrbitStage.accent)
                        .frame(width: Self.markSize, height: Self.markSize)
                        .blur(radius: 50)
                        .opacity(frame.glow)
                        .scaleEffect(1 + frame.glow)

                    OrbitTrail(progress: frame.orbit, satellite: frame.satellite)
                        .frame(width: Self.markSize * 1.9, height: Self.markSize * 0.78)
                        .rotationEffect(.degrees(-16))
                        .opacity(frame.orbitOpacity)

                    Image("LaunchMark")
                        .resizable()
                        .scaledToFit()
                        .frame(width: Self.markSize, height: Self.markSize)
                        .scaleEffect(frame.markScale)
                        .opacity(frame.markOpacity)
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
        } keyframes: { _ in
            KeyframeTrack(\.orbit) {
                LinearKeyframe(0, duration: 0.10)
                CubicKeyframe(1, duration: 0.50)
            }
            KeyframeTrack(\.satellite) {
                LinearKeyframe(0, duration: 0.10)
                CubicKeyframe(1.15, duration: 0.62)
            }
            KeyframeTrack(\.orbitOpacity) {
                LinearKeyframe(1, duration: 0.72)
                LinearKeyframe(0, duration: 0.18)
            }
            KeyframeTrack(\.markScale) {
                LinearKeyframe(1, duration: 0.60)
                SpringKeyframe(0.86, duration: 0.12, spring: .snappy)
                CubicKeyframe(14, duration: 0.48)
            }
            KeyframeTrack(\.markOpacity) {
                LinearKeyframe(1, duration: 0.80)
                LinearKeyframe(0, duration: 0.25)
            }
            KeyframeTrack(\.glow) {
                LinearKeyframe(0, duration: 0.66)
                CubicKeyframe(0.9, duration: 0.08)
                CubicKeyframe(0, duration: 0.35)
            }
            KeyframeTrack(\.window) {
                LinearKeyframe(0, duration: 0.72)
                CubicKeyframe(1, duration: 0.48)
            }
        }
    }

    // MARK: Reduce Motion

    private var reducedMotionSplash: some View {
        ZStack {
            Self.background.ignoresSafeArea()
            Image("LaunchMark")
                .resizable()
                .scaledToFit()
                .frame(width: Self.markSize, height: Self.markSize)
        }
        .opacity(started ? 0 : 1)
        .animation(.easeOut(duration: 0.3), value: started)
    }

    // MARK: Timeline

    private func run() async {
        // Let the first frame (identical to the launch screen) land.
        try? await Task.sleep(for: .milliseconds(120))
        started = true
        if reduceMotion {
            if hapticsEnabled { haptics.playGentle() }
            onReveal()
            try? await Task.sleep(for: .milliseconds(320))
        } else {
            if hapticsEnabled { haptics.playLaunch() }
            try? await Task.sleep(for: .seconds(SplashHaptics.burst))
            onReveal()
            try? await Task.sleep(for: .seconds(Self.duration - SplashHaptics.burst))
        }
        onFinish()
    }
}

/// Animated values for one frame of the splash.
struct SplashFrame {
    /// 0…1 — how much of the orbit is drawn.
    var orbit: CGFloat = 0
    /// Satellite position along the orbit, in turns.
    var satellite: CGFloat = 0
    var orbitOpacity: Double = 1
    var markScale: CGFloat = 1
    var markOpacity: Double = 1
    var glow: Double = 0
    /// 0…1 — size of the window onto the app.
    var window: CGFloat = 0
}

/// A lime orbit drawn as a trimmed ellipse with a satellite riding along it.
private struct OrbitTrail: View {
    let progress: CGFloat
    let satellite: CGFloat

    var body: some View {
        GeometryReader { proxy in
            let a = proxy.size.width / 2
            let b = proxy.size.height / 2
            let angle = Double(satellite) * 2 * .pi - .pi / 2
            ZStack {
                Ellipse()
                    .trim(from: 0, to: progress)
                    .stroke(
                        OrbitStage.accent,
                        style: StrokeStyle(lineWidth: 3, lineCap: .round)
                    )
                    .shadow(color: OrbitStage.accent.opacity(0.6), radius: 6)
                Circle()
                    .fill(OrbitStage.accent)
                    .frame(width: 10, height: 10)
                    .shadow(color: OrbitStage.accent, radius: 8)
                    .offset(x: a * CGFloat(cos(angle)), y: b * CGFloat(sin(angle)))
                    .opacity(progress > 0.02 ? 1 : 0)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
}

#Preview("Splash") {
    ZStack {
        Text("Приложение под сплэшем")
        SplashView(onFinish: {}, hapticsEnabled: false)
    }
}
