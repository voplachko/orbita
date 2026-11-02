import SwiftUI
import OrbitaEngine

/// Spaces tab: total, income allocation, list of Spaces, create (F01).
struct SpacesListView: View {
    @Environment(AppModel.self) private var model
    @State private var showsCreate = false
    @State private var showsTransfer = false
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: OrbitSpacing.l) {
                    total

                    if model.spaces.count <= 1 && model.snapshot.totalBalanceInHome.isZero {
                        EmptyStateView(
                            art: .emptySpaces,
                            title: "Создайте первый Space",
                            message: "Разложите деньги по назначению: аренда, подушка, поездка.",
                            actionTitle: "Создать Space"
                        ) {
                            showsCreate = true
                        }
                        .frame(maxWidth: .infinity)
                    } else {
                        rulesLink
                        VStack(spacing: OrbitSpacing.s) {
                            ForEach(model.spaces) { space in
                                NavigationLink(value: SpaceRoute.detail(space.id)) {
                                    SpaceCard(space: space, homeEquivalent: model.homeEquivalent(of: space), layout: .row)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        Button("Новый Space", systemImage: "plus") { showsCreate = true }
                            .buttonStyle(.orbit(.secondary))
                    }
                }
                .padding(.horizontal, OrbitSpacing.screen)
                .padding(.bottom, OrbitSpacing.xl)
            }
            .background(.orbitBackground)
            .navigationTitle("Spaces")
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Button("Перевод", systemImage: "arrow.left.arrow.right") { showsTransfer = true }
                        .disabled(model.spaces.count < 2)
                    Button("Новый Space", systemImage: "plus") { showsCreate = true }
                }
            }
            .spaceDestinations()
            .onChange(of: model.pendingDeepLink, initial: true) { _, _ in
                guard case .space(let id)? = model.consumeDeepLink(where: { if case .space = $0 { true } else { false } }) else { return }
                path = NavigationPath()
                path.append(SpaceRoute.detail(id))
            }
            .sheet(isPresented: $showsCreate) {
                CreateSpaceFlow()
            }
            .sheet(isPresented: $showsTransfer) {
                MoveMoneySheet(
                    initialSourceID: model.snapshot.systemFreeSpace.id,
                    initialDestinationID: model.spaces.first { !$0.isSystem }?.id
                )
            }
        }
    }

    private var total: some View {
        let hasForeign = model.spaces.contains { $0.currency != model.snapshot.homeCurrency }
        return VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
            Text("Всего во всех Spaces")
                .orbitFont(.secondary)
                .foregroundStyle(.orbitTextSecondary)
            MoneyText(money: model.snapshot.totalBalanceInHome, style: .screenTitle, approximate: hasForeign)
                .foregroundStyle(.orbitTextPrimary)
        }
        .accessibilityElement(children: .combine)
    }

    private var rulesLink: some View {
        NavigationLink(value: SpaceRoute.incomeRules) {
            HStack(spacing: OrbitSpacing.s) {
                Image(systemName: "arrow.triangle.branch")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.orbitTextPrimary)
                    .frame(width: 36, height: 36)
                    .background(.orbitSurfaceSecondary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                    Text("Распределение дохода")
                        .orbitFont(.body, weight: .semibold)
                        .foregroundStyle(.orbitTextPrimary)
                    Text(rulesSubtitle)
                        .orbitFont(.caption)
                        .foregroundStyle(.orbitTextSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.orbitTextSecondary)
                    .accessibilityHidden(true)
            }
            .orbitCard()
        }
        .buttonStyle(.plain)
    }

    private var rulesSubtitle: String {
        let count = model.snapshot.rules.count
        guard count > 0 else { return "Правил нет — весь доход идёт в Свободные" }
        return "\(count) \(OrbitPlural.form(count, one: "правило", few: "правила", many: "правил")) · остаток в Свободные"
    }
}

#Preview("Spaces") {
    SpacesListView().environment(AppModel.preview())
}

#Preview("Spaces · fresh") {
    SpacesListView().environment(AppModel.preview(.fresh))
}
