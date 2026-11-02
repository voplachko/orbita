import SwiftUI
import OrbitaEngine

/// One Space: balance, goal, auto top-up, payments, actions (F01).
struct SpaceDetailView: View {
    let spaceID: UUID

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var sheet: Sheet?

    enum Sheet: Identifiable {
        case topUp, moveOut, edit, delete, rule
        var id: Self { self }
    }

    var body: some View {
        Group {
            if let space = model.space(spaceID) {
                content(space)
            } else {
                EmptyStateView(art: .emptySpaces, title: "Space удалён", message: "Его деньги перенесены.")
            }
        }
        .background(.orbitBackground)
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: model.space(spaceID) == nil) { _, isDeleted in
            if isDeleted { dismiss() }
        }
        .sheet(item: $sheet) { sheet in
            sheetContent(sheet)
        }
    }

    // MARK: Content

    private func content(_ space: Space) -> some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: OrbitSpacing.l) {
                SpaceHeaderCard(space: space, homeEquivalent: model.homeEquivalent(of: space), plan: model.goalPlan(for: space))

                if let plan = model.goalPlan(for: space), plan.isReached {
                    GoalReachedCard(hasRule: model.rule(for: space.id) != nil) {
                        try? model.setRule(nil, for: space.id)
                    }
                }

                actions(space)

                if space.kind != .free {
                    autoTopUp(space)
                }

                if !payments(of: space).isEmpty {
                    paymentsSection(space)
                }

                if let group = model.sharedGroup(forSpace: space.id) {
                    SharedGroupLink(group: group)
                }
            }
            .padding(.horizontal, OrbitSpacing.screen)
            .padding(.bottom, OrbitSpacing.xl)
        }
        .navigationTitle(space.name)
        .toolbar {
            if !space.isSystem {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("Изменить", systemImage: "pencil") { sheet = .edit }
                        Button("Удалить", systemImage: "trash", role: .destructive) { sheet = .delete }
                    } label: {
                        Image(systemName: "ellipsis")
                            .accessibilityLabel("Действия")
                    }
                }
            }
        }
    }

    private func actions(_ space: Space) -> some View {
        HStack(spacing: OrbitSpacing.s) {
            if !space.isSystem {
                Button("Пополнить") { sheet = .topUp }
                    .buttonStyle(.orbit(.primary))
            }
            Button("Перевести") { sheet = .moveOut }
                .buttonStyle(.orbit(space.isSystem ? .primary : .secondary))
                .disabled(!space.balance.isPositive)
        }
    }

    private func autoTopUp(_ space: Space) -> some View {
        VStack(alignment: .leading, spacing: OrbitSpacing.s) {
            SectionHeader(title: "Автопополнение")
            Button {
                sheet = .rule
            } label: {
                HStack(spacing: OrbitSpacing.s) {
                    Image(systemName: "arrow.triangle.branch")
                        .foregroundStyle(.orbitTextPrimary)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                        Text(model.rule(for: space.id)?.kind.summary ?? "Не настроено")
                            .orbitFont(.body)
                            .foregroundStyle(.orbitTextPrimary)
                        Text("Срабатывает при каждом подтверждённом доходе")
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
            .accessibilityHint("Настроить автопополнение")
        }
    }

    private func payments(of space: Space) -> [ScheduledPayment] {
        model.snapshot.payments
            .filter { $0.sourceSpaceID == space.id }
            .sorted { nextDue($0) < nextDue($1) }
    }

    /// Next occurrence on or after today.
    private func nextDue(_ payment: ScheduledPayment) -> CalendarDay {
        payment.schedule.nextOccurrence(after: model.today.adding(days: -1)) ?? model.today
    }

    private func paymentsSection(_ space: Space) -> some View {
        VStack(alignment: .leading, spacing: OrbitSpacing.s) {
            SectionHeader(title: "Платежи из этого Space")
            VStack(spacing: 0) {
                ForEach(payments(of: space)) { payment in
                    HStack {
                        VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                            Text(payment.name)
                                .orbitFont(.body)
                                .foregroundStyle(.orbitTextPrimary)
                            Text("Следующий — \(nextDue(payment).dayMonth)")
                                .orbitFont(.caption)
                                .foregroundStyle(.orbitTextSecondary)
                        }
                        Spacer()
                        MoneyText(money: payment.amount, style: .body, weight: .semibold)
                            .foregroundStyle(.orbitTextPrimary)
                    }
                    .padding(.vertical, OrbitSpacing.xs)
                    .accessibilityElement(children: .combine)
                }
            }
            .orbitCard()
        }
    }

    // MARK: Sheets

    @ViewBuilder
    private func sheetContent(_ sheet: Sheet) -> some View {
        switch sheet {
        case .topUp:
            MoveMoneySheet(initialSourceID: model.snapshot.systemFreeSpace.id, initialDestinationID: spaceID)
        case .moveOut:
            MoveMoneySheet(initialSourceID: spaceID, initialDestinationID: defaultDestination)
        case .edit:
            EditSpaceSheet(spaceID: spaceID)
        case .delete:
            DeleteSpaceSheet(spaceID: spaceID)
        case .rule:
            RuleEditorSheet(spaceID: spaceID)
        }
    }

    private var defaultDestination: UUID? {
        let free = model.snapshot.systemFreeSpace.id
        return free == spaceID ? model.spaces.first { $0.id != spaceID }?.id : free
    }
}

// MARK: - Shared group link

/// Entry to the shared group from its Space (F05).
private struct SharedGroupLink: View {
    let group: SharedGroup
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationLink(value: SpaceRoute.shared(group.id)) {
            HStack(spacing: OrbitSpacing.s) {
                MemberAvatarStack(members: group.orderedMembers)
                VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                    Text("Общий Space · \(group.members.count) \(OrbitPlural.form(group.members.count, one: "участник", few: "участника", many: "участников"))")
                        .orbitFont(.body, weight: .semibold)
                        .foregroundStyle(.orbitTextPrimary)
                    Text(subtitle)
                        .orbitFont(.caption)
                        .foregroundStyle(.orbitTextSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.orbitTextSecondary)
                    .accessibilityHidden(true)
            }
            .orbitCard()
        }
        .buttonStyle(.plain)
    }

    private var subtitle: String {
        let transfers = SharedLedger.settlement(group).count
        let collected = SharedLedger.collected(group, in: model.snapshot).formatted(wholeUnitsOnly: true)
        let debts = transfers == 0 ? "все в расчёте" : "\(transfers) \(OrbitPlural.form(transfers, one: "перевод", few: "перевода", many: "переводов")) до расчёта"
        return "Собрано \(collected) · \(debts)"
    }
}

// MARK: - Header

/// Ink stage with balance, goal progress and plan.
private struct SpaceHeaderCard: View {
    let space: Space
    let homeEquivalent: Money
    let plan: GoalPlan?

    var body: some View {
        VStack(alignment: .leading, spacing: OrbitSpacing.m) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: OrbitSpacing.xs) {
                    Label(space.kind.title, systemImage: space.symbol)
                        .orbitFont(.secondary)
                        .foregroundStyle(OrbitStage.textSecondary)
                    MoneyText(money: space.balance, style: .hero)
                        .foregroundStyle(OrbitStage.textPrimary)
                    if homeEquivalent.currency != space.currency {
                        MoneyText(money: homeEquivalent, style: .secondary, approximate: true)
                            .foregroundStyle(OrbitStage.textSecondary)
                    }
                }
                Spacer(minLength: OrbitSpacing.s)
                if let plan {
                    GoalProgressRing(progress: plan.progress, size: 64, onStage: true)
                }
            }

            if let plan {
                VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                    Text("Цель \(plan.target.formatted())\(dateSuffix)")
                        .foregroundStyle(OrbitStage.textPrimary)
                    Text(planLine(plan))
                        .foregroundStyle(plan.isReached ? OrbitStage.accent : OrbitStage.textSecondary)
                }
                .orbitFont(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(OrbitSpacing.l)
        .background {
            ZStack(alignment: .topTrailing) {
                OrbitStage.background
                OrbitRingsDecoration()
                    .frame(width: 160, height: 160)
                    .offset(x: 50, y: -50)
                    .accessibilityHidden(true)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: OrbitRadius.container, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var dateSuffix: String {
        guard let date = space.targetDate else { return "" }
        return " к \(date.dayMonth) \(date.year)"
    }

    private func planLine(_ plan: GoalPlan) -> String {
        if plan.isReached { return "Цель достигнута" }
        if let perIncome = plan.suggestedPerIncome {
            return "Осталось \(plan.remaining.formatted()) · ≈ \(perIncome.formatted()) с каждого из \(plan.incomesUntilTarget) доходов"
        }
        return "Осталось \(plan.remaining.formatted())"
    }
}

/// Shown once the target is reached (F01 AC8).
private struct GoalReachedCard: View {
    let hasRule: Bool
    let turnOffRule: () -> Void
    @State private var appeared = false

    var body: some View {
        HStack(spacing: OrbitSpacing.m) {
            OrbitIllustration(art: .goalCompleted, cornerRadius: OrbitRadius.card)
                .frame(width: 88)
            VStack(alignment: .leading, spacing: OrbitSpacing.xs) {
                Text("Цель достигнута")
                    .orbitFont(.body, weight: .semibold)
                    .foregroundStyle(.orbitTextPrimary)
                if hasRule {
                    Text("Автопополнение больше не нужно.")
                        .orbitFont(.secondary)
                        .foregroundStyle(.orbitTextSecondary)
                    Button("Выключить автопополнение", action: turnOffRule)
                        .buttonStyle(.orbit(.ghost, fullWidth: false))
                        .padding(.leading, -OrbitSpacing.l)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .orbitCard()
        .onAppear { appeared = true }
        .sensoryFeedback(.success, trigger: appeared)
    }
}

#Preview("Space · cushion") {
    NavigationStack {
        SpaceDetailView(spaceID: DemoIDs.cushion)
    }
    .environment(AppModel.preview())
}

#Preview("Space · obligations") {
    NavigationStack {
        SpaceDetailView(spaceID: DemoIDs.obligations)
    }
    .environment(AppModel.preview())
}

#Preview("Space · goal reached") {
    NavigationStack {
        SpaceDetailView(spaceID: DemoIDs.cushion)
    }
    .environment(AppModel.preview(.goalReached))
}
