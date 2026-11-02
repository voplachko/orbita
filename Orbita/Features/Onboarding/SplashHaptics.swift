import CoreHaptics
import UIKit

/// The signature launch haptic, synced to SplashView's keyframes (Docs/08_LAUNCH_AND_SPLASH.md).
///
///  0.10–0.60 s  «орбита»   continuous hum that swells with the drawing ring
///  0.72 s       «удар»     strong, round transient — the mark bursts and the app is revealed
///  0.95 s       «щелчок»   light, crisp transient — the app settles into place
///
/// Core Haptics where supported (iPhone 8+); otherwise two UIKit impacts at the same moments.
@MainActor
final class SplashHaptics {
    static let hum = (start: 0.10, end: 0.60)
    static let burst = 0.72
    static let settle = 0.95

    private var engine: CHHapticEngine?
    private let supportsCoreHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics

    /// Creates and starts the engine early so the first event isn't late.
    func prepare() {
        guard supportsCoreHaptics, engine == nil else { return }
        do {
            let engine = try CHHapticEngine()
            engine.isAutoShutdownEnabled = true
            engine.playsHapticsOnly = true
            engine.resetHandler = { [weak engine] in
                try? engine?.start()
            }
            try engine.start()
            self.engine = engine
        } catch {
            engine = nil
        }
    }

    /// Full sequence for the cinematic splash.
    func playLaunch() {
        guard let engine else { return playFallback() }
        do {
            let player = try engine.makePlayer(with: try Self.launchPattern())
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            playFallback()
        }
    }

    /// A single soft tap for the Reduce Motion variant.
    func playGentle() {
        let generator = UIImpactFeedbackGenerator(style: .soft)
        generator.prepare()
        generator.impactOccurred(intensity: 0.6)
    }

    func stop() {
        engine?.stop(completionHandler: nil)
        engine = nil
    }

    // MARK: Pattern

    static func launchPattern() throws -> CHHapticPattern {
        let humEvent = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.55),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.25),
            ],
            relativeTime: Self.hum.start,
            duration: Self.hum.end - Self.hum.start
        )
        let burstEvent = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.55),
            ],
            relativeTime: Self.burst
        )
        let settleEvent = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.45),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.9),
            ],
            relativeTime: Self.settle
        )
        // The hum swells while the orbit draws, then fades just before the burst.
        let swell = CHHapticParameterCurve(
            parameterID: .hapticIntensityControl,
            controlPoints: [
                CHHapticParameterCurve.ControlPoint(relativeTime: Self.hum.start, value: 0.25),
                CHHapticParameterCurve.ControlPoint(relativeTime: 0.45, value: 1.0),
                CHHapticParameterCurve.ControlPoint(relativeTime: Self.hum.end, value: 0.1),
            ],
            relativeTime: 0
        )
        let sharpen = CHHapticParameterCurve(
            parameterID: .hapticSharpnessControl,
            controlPoints: [
                CHHapticParameterCurve.ControlPoint(relativeTime: Self.hum.start, value: -0.2),
                CHHapticParameterCurve.ControlPoint(relativeTime: Self.hum.end, value: 0.3),
            ],
            relativeTime: 0
        )
        return try CHHapticPattern(events: [humEvent, burstEvent, settleEvent], parameterCurves: [swell, sharpen])
    }

    private func playFallback() {
        let heavy = UIImpactFeedbackGenerator(style: .heavy)
        let light = UIImpactFeedbackGenerator(style: .rigid)
        heavy.prepare()
        light.prepare()
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.burst))
            heavy.impactOccurred(intensity: 1)
            try? await Task.sleep(for: .seconds(Self.settle - Self.burst))
            light.impactOccurred(intensity: 0.5)
        }
    }
}
