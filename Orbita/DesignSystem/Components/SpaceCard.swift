import SwiftUI
import OrbitaEngine

/// A Money Space in a grid (`.compact`) or a list (`.row`).
struct SpaceCard: View {
    enum Layout { case compact, row }

    let space: Space
    /// The balance in the home currency, for foreign-currency Spaces.
    var homeEquivalent: Money?
    var layout: Layout = .compact

    var body: some View {
        Group {
            switch layout {
            case .compact: compact
            case .row: row
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("space.\(space.id.uuidString)")
    }

    private var compact: some View {
        VStack(alignment: .leading, spacing: OrbitSpacing.s) {
            HStack {
                icon
                Spacer()
                if let progress = space.progress {
                    GoalProgressRing(progress: progress, size: 28)
                }
            }
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                title
                MoneyText(money: space.balance, style: .body, weight: .semibold, wholeUnitsOnly: true)
                    .foregroundStyle(.orbitTextPrimary)
                equivalent
            }
        }
        .frame(maxWidth: .infinity, minHeight: 132, alignment: .leading)
        .orbitCard()
    }

    private var row: some View {
        HStack(spacing: OrbitSpacing.s) {
            icon
            VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                title
                if let target = space.target, let progress = space.progress {
                    Text("\(Int(NSDecimalNumber(decimal: progress * 100).doubleValue))% из \(target.formatted(wholeUnitsOnly: true))")
                        .orbitFont(.caption)
                        .foregroundStyle(.orbitTextSecondary)
                }
            }
            Spacer(minLength: OrbitSpacing.xs)
            VStack(alignment: .trailing, spacing: OrbitSpacing.xxs) {
                MoneyText(money: space.balance, style: .body, weight: .semibold)
                    .foregroundStyle(.orbitTextPrimary)
                equivalent
            }
        }
        .orbitCard()
    }

    private var icon: some View {
        Image(systemName: space.symbol)
            .symbolRenderingMode(.hierarchical)
            .font(.body.weight(.semibold))
            .foregroundStyle(.orbitTextPrimary)
            .frame(width: 36, height: 36)
            .background(.orbitSurfaceSecondary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(alignment: .bottomTrailing) {
                if space.isShared {
                    Image(systemName: "person.2.fill")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.orbitTextOnAccent)
                        .padding(3)
                        .background(.orbitAccent, in: Circle())
                        .offset(x: 4, y: 4)
                }
            }
            .accessibilityHidden(true)
    }

    private var title: some View {
        Text(space.name)
            .orbitFont(.secondary)
            .foregroundStyle(.orbitTextSecondary)
            .lineLimit(1)
    }

    @ViewBuilder
    private var equivalent: some View {
        if let homeEquivalent, homeEquivalent.currency != space.currency {
            MoneyText(money: homeEquivalent, style: .caption, approximate: true)
                .foregroundStyle(.orbitTextSecondary)
        }
    }
}

#Preview("SpaceCard") {
    let snapshot = DemoData.snapshot(.default)
    ScrollView(.vertical, showsIndicators: false) {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
            ForEach(snapshot.spaces) { space in
                SpaceCard(space: space, homeEquivalent: snapshot.toHome(space.balance))
            }
        }
        VStack(spacing: 12) {
            ForEach(snapshot.spaces) { space in
                SpaceCard(space: space, homeEquivalent: snapshot.toHome(space.balance), layout: .row)
            }
        }
    }
    .padding()
    .background(.orbitBackground)
}
