//
//  OrbitaApp.swift
//  Orbita
//
//  Created by Vsevolod Oplachko on 28.10.2026.
//

import SwiftUI
import OrbitaEngine

@main
struct OrbitaApp: App {
    @State private var model = AppModel(launchScenario: LaunchArguments.demoScenario)
    @State private var showsSplash = !LaunchArguments.skipOnboarding
    /// The app under the splash starts slightly enlarged and settles when revealed.
    @State private var revealed = LaunchArguments.skipOnboarding

    var body: some Scene {
        WindowGroup {
            ZStack {
                Group {
                    if model.showsOnboarding {
                        OnboardingView()
                            .transition(.opacity)
                    } else {
                        RootView()
                            .transition(.opacity)
                    }
                }
                .scaleEffect(revealed ? 1 : 1.08)
                .animation(.spring(duration: 0.55, bounce: 0.12), value: revealed)

                if showsSplash {
                    // Takes over from LaunchScreen.storyboard: orbit → burst → reveal.
                    SplashView(
                        onReveal: { revealed = true },
                        onFinish: { showsSplash = false },
                        hapticsEnabled: model.launchHapticsEnabled
                    )
                    .zIndex(1)
                }
            }
            .onOpenURL { url in model.open(url) }
            .animation(.easeInOut(duration: 0.35), value: model.showsOnboarding)
            .environment(model)
            .preferredColorScheme(model.appearance.colorScheme)
            .tint(Color.orbitLink)
            .scrollIndicators(.hidden) // all scroll views, lists, forms and sheets
        }
    }
}

/// Launch arguments for demos and UI tests, e.g. `-demoScenario overspent`.
enum LaunchArguments {
    static var demoScenario: DemoScenario? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-demoScenario"),
              arguments.indices.contains(index + 1)
        else { return nil }
        return DemoScenario(rawValue: arguments[index + 1])
    }

    /// `-skipOnboarding` — straight to the app, no splash (UI tests, demos).
    static var skipOnboarding: Bool {
        ProcessInfo.processInfo.arguments.contains("-skipOnboarding")
    }

    /// `-resetState` — forget preferences and saved data before launch (UI tests).
    static var resetState: Bool {
        ProcessInfo.processInfo.arguments.contains("-resetState")
    }
}
