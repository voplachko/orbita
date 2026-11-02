import SwiftUI
import OrbitaEngine

/// Home, Docs/04_SCREEN_MAP.md §3.
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var heroNamespace
    @State private var showsSafeToSpend = false
    @State private var showsAfford = false
    @State private var showsTransfer = false
    @State private var showsPlanner = false
    @State private var affordPrefill = AffordPrefill()

    struct AffordPrefill {
        var title = ""
        var amount: Money?
    }

    private let heroTransitionID = "safeToSpend"

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: OrbitSpacing.l) {
                    header

                    HeroBalanceCard(result: model.safeToSpend, delta: model.stsDelta) {
                        showsSafeToSpend = true
                    }
                    .matchedTransitionSource(id: heroTransitionID, in: heroNamespace)

                    quickActions
                    if model.showsWelcomeTips {
                        WelcomeTipsCard { model.dismissWelcomeTips() }
                            .transition(.opacity)
                    }
                    banners
                    upcoming
                    spacesSection
                    forecast
                }
                .padding(.horizontal, OrbitSpacing.screen)
                .padding(.top, OrbitSpacing.xs)
                .padding(.bottom, OrbitSpacing.xl)
            }
            .background(.orbitBackground)
            .toolbar(.hidden, for: .navigationBar)
            .spaceDestinations()
            .onChange(of: model.pendingDeepLink, initial: true) { _, _ in handleDeepLink() }
            .fullScreenCover(isPresented: $showsAfford, onDismiss: { affordPrefill = AffordPrefill() }) {
                CanIAffordItFlow(title: affordPrefill.title, amount: affordPrefill.amount)
            }
            .fullScreenCover(isPresented: $showsPlanner) {
                BorderlessPlannerView()
            }
            .sheet(isPresented: $showsTransfer) {
                MoveMoneySheet(
                    initialSourceID: model.snapshot.systemFreeSpace.id,
                    initialDestinationID: model.spaces.first { !$0.isSystem }?.id
                )
            }
            .sheet(isPresented: $showsSafeToSpend) {
                SafeToSpendDetailView()
                    .orbitZoomTransition(sourceID: heroTransitionID, in: heroNamespace, enabled: !reduceMotion)
            }
        }
    }

    // MARK: Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
            Text(model.today.weekdayDayMonth.capitalizedFirstLetter)
                .orbitFont(.secondary)
                .foregroundStyle(.orbitTextSecondary)
            Text(model.userName.isEmpty ? "Привет!" : "Привет, \(model.userName)")
                .orbitFont(.screenTitle)
                .foregroundStyle(.orbitTextPrimary)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.top, OrbitSpacing.m)
    }

    private func handleDeepLink() {
        let link = model.consumeDeepLink { link in
            switch link {
            case .safeToSpend, .afford, .planner: true
            default: false
            }
        }
        switch link {
        case .safeToSpend:
            showsSafeToSpend = true
        case .afford(let title, let amount):
            affordPrefill = AffordPrefill(title: title, amount: amount)
            showsAfford = true
        case .planner:
            showsPlanner = true
        default:
            break
        }
    }

    private var quickActions: some View {
        HStack(spacing: OrbitSpacing.s) {
            QuickActionButton(title: "Хочу купить", symbol: "cart.badge.questionmark") {
                showsAfford = true
            }
            .accessibilityIdentifier("home.afford")
            QuickActionButton(title: "Перевести", symbol: "arrow.left.arrow.right") {
                showsTransfer = true
            }
            .disabled(model.spaces.count < 2)
            QuickActionButton(title: "Поездка", symbol: "airplane") {
                showsPlanner = true
            }
        }
    }

    @ViewBuilder
    private var banners: some View {
        if !model.safeToSpend.period.endsAtIncome {
            InlineBanner(
                kind: .info,
                title: "Добавьте доход для точного расчёта",
                message: "Пока Safe to Spend считается до конца месяца."
            )
        }
        if let day = model.projection.firstNegativeDay, !model.safeToSpend.isOverspent {
            InlineBanner(
                kind: .warning,
                title: "\(day.dayMonth.capitalizedFirstLetter) свободные деньги закончатся",
                message: "Если тратить, как обычно: \(model.projection.habitDailySpend.formatted()) в день."
            )
        }
    }

    @ViewBuilder
    private var upcoming: some View {
        let events = model.upcomingEvents(limit: 6)
        if !events.isEmpty {
            VStack(alignment: .leading, spacing: OrbitSpacing.s) {
                SectionHeader(title: "Ближайшее", actionTitle: "Все") {
                    model.selectedTab = .timeline
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: OrbitSpacing.s) {
                        ForEach(events) { event in
                            UpcomingEventCard(event: event)
                        }
                    }
                    .padding(.horizontal, OrbitSpacing.screen)
                    .padding(.vertical, OrbitSpacing.xs)
                }
                .padding(.horizontal, -OrbitSpacing.screen)
            }
        }
    }

    @ViewBuilder
    private var spacesSection: some View {
        let spaces = model.spaces
        VStack(alignment: .leading, spacing: OrbitSpacing.s) {
            SectionHeader(title: "Spaces", actionTitle: spaces.count > 4 ? "Все" : nil) {
                model.selectedTab = .spaces
            }
            if spaces.count <= 1 {
                EmptyStateView(
                    art: .emptySpaces,
                    title: "Создайте первый Space",
                    message: "Разложите деньги по назначению: аренда, подушка, поездка."
                )
                .frame(maxWidth: .infinity)
            } else {
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: OrbitSpacing.s), GridItem(.flexible())],
                    spacing: OrbitSpacing.s
                ) {
                    ForEach(spaces.prefix(4)) { space in
                        NavigationLink(value: SpaceRoute.detail(space.id)) {
                            SpaceCard(space: space, homeEquivalent: model.homeEquivalent(of: space))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var forecast: some View {
        let points = Array(model.projection.points.prefix(30))
        if let lowest = points.min(by: { $0.free < $1.free }) {
            VStack(alignment: .leading, spacing: OrbitSpacing.s) {
                SectionHeader(title: "Прогноз на 30 дней")
                VStack(alignment: .leading, spacing: OrbitSpacing.s) {
                    HStack(alignment: .firstTextBaseline, spacing: OrbitSpacing.xxs) {
                        Text("Минимум")
                            .foregroundStyle(.orbitTextSecondary)
                        MoneyText(money: lowest.free, style: .secondary, weight: .semibold)
                            .foregroundStyle(lowest.free.isNegative ? Color.orbitCritical : Color.orbitTextPrimary)
                        Text("· \(lowest.day.dayMonth)")
                            .foregroundStyle(.orbitTextSecondary)
                    }
                    .orbitFont(.secondary)
                    ForecastChart(points: points)
                }
                .orbitCard()
            }
        }
    }
}

// MARK: - Helpers

/// "Как читать Orbita" — three hints on Home after the onboarding, until dismissed.
struct WelcomeTipsCard: View {
    let onDismiss: () -> Void

    private static let tips: [(symbol: String, text: String)] = [
        ("hand.tap", "Нажмите на «Можно потратить» — увидите расчёт по строчкам."),
        ("cart.badge.questionmark", "Перед крупной покупкой загляните в «Хочу купить»."),
        ("hand.draw", "В Timeline покупки можно перетаскивать по дням — прогноз пересчитается сразу."),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: OrbitSpacing.s) {
            HStack {
                Text("Как читать Orbita")
                    .orbitFont(.body, weight: .semibold)
                    .foregroundStyle(.orbitTextPrimary)
                Spacer()
                Button("Понятно", action: onDismiss)
                    .orbitFont(.secondary, weight: .semibold)
                    .foregroundStyle(.orbitLink)
                    .frame(minHeight: OrbitSize.minTapTarget)
            }
            ForEach(Self.tips.indices, id: \.self) { index in
                Label {
                    Text(Self.tips[index].text)
                        .orbitFont(.secondary)
                        .foregroundStyle(.orbitTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: Self.tips[index].symbol)
                        .foregroundStyle(.orbitTextPrimary)
                        .frame(width: 24)
                }
            }
        }
        .orbitCard()
        .accessibilityElement(children: .contain)
    }
}

/// A compact action tile under the Hero card.
struct QuickActionButton: View {
    let title: String
    let symbol: String
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            VStack(spacing: OrbitSpacing.xxs) {
                Image(systemName: symbol)
                    .font(.body.weight(.semibold))
                    .accessibilityHidden(true)
                Text(title)
                    .orbitFont(.caption, weight: .semibold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(.orbitTextPrimary)
            .padding(.vertical, OrbitSpacing.s)
            .frame(maxWidth: .infinity, minHeight: OrbitSize.minTapTarget + 16)
            .background(.orbitSurface, in: RoundedRectangle(cornerRadius: OrbitRadius.field, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: OrbitRadius.field, style: .continuous)
                    .strokeBorder(.orbitSeparator, lineWidth: 1)
            )
            .opacity(isEnabled ? 1 : 0.4)
        }
        .buttonStyle(.plain)
    }
}

extension String {
    var capitalizedFirstLetter: String {
        self.prefix(1).uppercased() + self.dropFirst()
    }
}

extension View {
    /// Zoom from a matched source; plain sheet when Reduce Motion is on.
    @ViewBuilder
    func orbitZoomTransition(sourceID: some Hashable, in namespace: Namespace.ID, enabled: Bool) -> some View {
        if enabled {
            navigationTransition(.zoom(sourceID: sourceID, in: namespace))
        } else {
            self
        }
    }
}

#Preview("Home · default") {
    HomeView().environment(AppModel.preview(.default))
}

#Preview("Home · overspent, dark") {
    HomeView()
        .environment(AppModel.preview(.overspent))
        .preferredColorScheme(.dark)
}

#Preview("Home · no income") {
    HomeView().environment(AppModel.preview(.noIncome))
}

#Preview("Home · fresh, AX3") {
    HomeView()
        .environment(AppModel.preview(.fresh))
        .dynamicTypeSize(.accessibility3)
}
