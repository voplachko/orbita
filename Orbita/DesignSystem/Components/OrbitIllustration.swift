import SwiftUI
import UIKit

/// Raster illustrations from Docs/Illustrations. Names match the image sets in
/// Assets.xcassets. Until a PNG is dropped into its slot, a code-drawn orbit is shown.
enum OrbitArt: String, CaseIterable {
    case orbitWelcome = "OrbitWelcome"
    case orbitConnected = "OrbitConnected"
    case orbitFreedom = "OrbitFreedom"
    case emptySpaces = "EmptySpaces"
    case goalCompleted = "GoalCompleted"
    case transferSuccess = "TransferSuccess"
    case orbitaMark = "OrbitaMark"

    var aspectRatio: CGFloat {
        switch self {
        case .orbitWelcome, .orbitConnected, .orbitFreedom: 3.0 / 4.0
        default: 1
        }
    }
}

/// Always sits on the ink stage, so one dark illustration serves both themes.
struct OrbitIllustration: View {
    let art: OrbitArt
    var cornerRadius: CGFloat = OrbitRadius.container

    var body: some View {
        ZStack {
            OrbitStage.background
            if let image = UIImage(named: art.rawValue) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                PlaceholderOrbit(art: art)
                    .padding(OrbitSpacing.l)
            }
        }
        .aspectRatio(art.aspectRatio, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// Temporary code-drawn art in the same visual language.
private struct PlaceholderOrbit: View {
    let art: OrbitArt

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                ForEach(0..<ringCount, id: \.self) { index in
                    Ellipse()
                        .stroke(OrbitStage.textPrimary.opacity(0.16 - Double(index) * 0.03), lineWidth: 1.5)
                        .frame(width: side * 0.86, height: side * (0.34 + Double(index) * 0.12))
                        .rotationEffect(.degrees(-20 + Double(index) * 32))
                }
                if showsSphere {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [OrbitStage.accent.opacity(0.9), OrbitStage.raised],
                                center: .topLeading,
                                startRadius: 2,
                                endRadius: side * 0.3
                            )
                        )
                        .frame(width: side * 0.32, height: side * 0.32)
                        .shadow(color: OrbitStage.accent.opacity(0.35), radius: side * 0.08)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    private var ringCount: Int {
        switch art {
        case .orbitFreedom: 3
        case .emptySpaces, .transferSuccess, .orbitaMark: 1
        default: 2
        }
    }

    private var showsSphere: Bool { art != .emptySpaces }
}

#Preview("Illustrations (placeholders)") {
    ScrollView(.vertical, showsIndicators: false) {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
            ForEach(OrbitArt.allCases, id: \.self) { art in
                OrbitIllustration(art: art)
            }
        }
        .padding()
    }
}
