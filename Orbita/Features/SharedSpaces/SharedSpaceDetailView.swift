import SwiftUI
import OrbitaEngine

/// A shared group: goal progress, contributions, who owes whom, feed (F05).
struct SharedSpaceDetailView: View {
    let groupID: UUID

    @Environment(AppModel.self) private var model
    @State private var sheet: Sheet?
    @State private var settleCount = 0
    @State private var error: String?

    enum Sheet: Identifiable {
        case expense, contribution
        var id: Self { self }
    }

    var body: some View {
        Group {
            if let group = model.sharedGroup(groupID) {
                content(group)
            } else {
                EmptyStateView(art: .emptySpaces, title: "Группа не найдена", message: "Возможно, Space удалён.")
            }
        }
        .background(.orbitBackground)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .expense: AddExpenseSheet(groupID: groupID)
            case .contribution: AddContributionSheet(groupID: groupID)
            }
        }
        .sensoryFeedback(.success, trigger: settleCount)
    }

    private var title: String {
        guard let group = model.sharedGroup(groupID), let space = model.space(group.spaceID) else { return "Общий Space" }
        return space.name
    }

    private func content(_ group: SharedGroup) -> some View {
        let totals = SharedLedger.contributions(of: group, in: model.snapshot)
        let collected = SharedLedger.collected(group, in: model.snapshot)
        let transfers = SharedLedger.settlement(group)

        return ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: OrbitSpacing.l) {
                InlineBanner(kind: .info, title: "Демо: участники и вклады симулируются", message: "Реальные приглашения и общий счёт появятся с банком-партнёром.")

                ProgressHeader(group: group, collected: collected)

                HStack(spacing: OrbitSpacing.s) {
                    Button("Добавить расход") { sheet = .expense }
                        .buttonStyle(.orbit(.primary))
                    Button("Внести") { sheet = .contribution }
                        .buttonStyle(.orbit(.secondary))
                }

                contributions(group, totals: totals)
                settlement(group, transfers: transfers)
                feed(group)
            }
            .padding(.horizontal, OrbitSpacing.screen)
            .padding(.bottom, OrbitSpacing.xl)
        }
    }

    // MARK: Sections

    private func contributions(_ group: SharedGroup, totals: [UUID: Money]) -> some View {
        let maxValue = totals.values.map(\.chartValue).max() ?? 1
        return VStack(alignment: .leading, spacing: OrbitSpacing.s) {
            SectionHeader(title: "Вклады")
            VStack(spacing: OrbitSpacing.s) {
                ForEach(group.orderedMembers) { member in
                    let amount = totals[member.id] ?? .zero(group.currency)
                    HStack(spacing: OrbitSpacing.s) {
                        MemberAvatar(member: member, size: 32)
                        VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                            Text(member.isMe ? "\(member.name) · вы" : member.name)
                                .orbitFont(.secondary, weight: member.isMe ? .semibold : nil)
                                .foregroundStyle(.orbitTextPrimary)
                            GeometryReader { proxy in
                                Capsule()
                                    .fill(Color.orbitSurfaceSecondary)
                                    .overlay(alignment: .leading) {
                                        Capsule()
                                            .fill(member.isMe ? Color.orbitChart1 : MemberAvatar.color(for: member))
                                            .frame(width: max(6, proxy.size.width * CGFloat(amount.chartValue / max(maxValue, 1))))
                                    }
                            }
                            .frame(height: 6)
                        }
                        MoneyText(money: amount, style: .secondary, weight: .semibold)
                            .foregroundStyle(.orbitTextPrimary)
                            .frame(minWidth: 64, alignment: .trailing)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .orbitCard()
            Text("Вклады копятся на цель и не влияют на долги.")
                .orbitFont(.caption)
                .foregroundStyle(.orbitTextSecondary)
        }
    }

    private func settlement(_ group: SharedGroup, transfers: [SettlementTransfer]) -> some View {
        VStack(alignment: .leading, spacing: OrbitSpacing.s) {
            SectionHeader(title: "Итог")
            VStack(alignment: .leading, spacing: OrbitSpacing.s) {
                if transfers.isEmpty {
                    Label("Все в расчёте", systemImage: "checkmark.circle.fill")
                        .orbitFont(.body, weight: .semibold)
                        .foregroundStyle(.orbitPositive)
                } else {
                    ForEach(Array(transfers.enumerated()), id: \.offset) { _, transfer in
                        if let from = group.member(transfer.fromID), let to = group.member(transfer.toID) {
                            HStack(spacing: OrbitSpacing.xs) {
                                MemberAvatar(member: from, size: 24)
                                Text(from.isMe ? "Вы" : from.name)
                                Image(systemName: "arrow.right")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.orbitTextSecondary)
                                    .accessibilityHidden(true)
                                MemberAvatar(member: to, size: 24)
                                Text(to.isMe ? "вам" : to.name)
                                Spacer()
                                MoneyText(money: transfer.amount, style: .body, weight: .semibold)
                            }
                            .orbitFont(.secondary)
                            .foregroundStyle(.orbitTextPrimary)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(from.name) должен \(to.name) \(MoneyFormat.spoken(transfer.amount))")
                        }
                    }
                    Button("Отметить как рассчитались") { settle(group) }
                        .buttonStyle(.orbit(.secondary))
                }
                if let error {
                    Label(error, systemImage: "exclamationmark.circle.fill")
                        .orbitFont(.caption)
                        .foregroundStyle(.orbitCritical)
                }
            }
            .orbitCard()
        }
    }

    private func feed(_ group: SharedGroup) -> some View {
        let items = FeedItem.items(for: group)
        return VStack(alignment: .leading, spacing: OrbitSpacing.s) {
            SectionHeader(title: "Лента")
            VStack(spacing: 0) {
                ForEach(items) { item in
                    FeedRow(item: item, group: group)
                }
            }
            .orbitCard()
        }
    }

    private func settle(_ group: SharedGroup) {
        do {
            try model.settleUp(groupID: group.id)
            error = nil
            settleCount += 1
        } catch let sharedError as SharedError {
            error = sharedError.message
        } catch {}
    }
}

// MARK: - Header

private struct ProgressHeader: View {
    let group: SharedGroup
    let collected: Money

    private var progress: Decimal {
        guard let target = group.target, target.isPositive else { return 0 }
        return min(collected.amount / target.amount, 1)
    }

    var body: some View {
        HStack(spacing: OrbitSpacing.l) {
            ZStack {
                GoalProgressRing(progress: progress, size: 120, onStage: true)
                Text("\(percent)%")
                    .orbitFont(.sectionTitle)
                    .monospacedDigit()
                    .foregroundStyle(OrbitStage.textPrimary)
            }
            VStack(alignment: .leading, spacing: OrbitSpacing.xs) {
                Text("Собрано")
                    .orbitFont(.secondary)
                    .foregroundStyle(OrbitStage.textSecondary)
                MoneyText(money: collected, style: .screenTitle)
                    .foregroundStyle(OrbitStage.textPrimary)
                if let target = group.target {
                    Text("из \(target.formatted())")
                        .orbitFont(.secondary)
                        .foregroundStyle(OrbitStage.textSecondary)
                }
                MemberAvatarStack(members: group.orderedMembers)
                    .padding(.top, OrbitSpacing.xxs)
            }
            Spacer(minLength: 0)
        }
        .padding(OrbitSpacing.l)
        .background(OrbitStage.background, in: RoundedRectangle(cornerRadius: OrbitRadius.container, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var percent: Int {
        Int((NSDecimalNumber(decimal: progress).doubleValue * 100).rounded())
    }
}

// MARK: - Feed

private struct FeedItem: Identifiable {
    enum Kind {
        case contribution(GroupContribution)
        case expense(GroupExpense)
        case settleUp(GroupSettleUp)
    }

    let kind: Kind
    let day: CalendarDay
    let id: String

    static func items(for group: SharedGroup) -> [FeedItem] {
        let contributions = group.contributions.map {
            FeedItem(kind: .contribution($0), day: $0.day, id: "c-\($0.id)")
        }
        let expenses = group.expenses.map {
            FeedItem(kind: .expense($0), day: $0.day, id: "e-\($0.id)")
        }
        let settleUps = group.settleUps.map {
            FeedItem(kind: .settleUp($0), day: $0.day, id: "s-\($0.id)")
        }
        return (contributions + expenses + settleUps).sorted { ($0.day, $0.id) > ($1.day, $1.id) }
    }
}

private struct FeedRow: View {
    let item: FeedItem
    let group: SharedGroup

    var body: some View {
        HStack(spacing: OrbitSpacing.s) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(.orbitTextPrimary)
                .frame(width: 32, height: 32)
                .background(.orbitSurfaceSecondary, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                Text(title)
                    .orbitFont(.secondary, weight: .semibold)
                    .foregroundStyle(.orbitTextPrimary)
                Text(subtitle)
                    .orbitFont(.caption)
                    .foregroundStyle(.orbitTextSecondary)
            }
            Spacer(minLength: OrbitSpacing.xs)
            if let amount {
                MoneyText(money: amount, style: .secondary, weight: .semibold)
                    .foregroundStyle(.orbitTextPrimary)
            }
        }
        .padding(.vertical, OrbitSpacing.xs)
        .opacity(isSettledExpense ? 0.55 : 1)
        .accessibilityElement(children: .combine)
    }

    private var symbol: String {
        switch item.kind {
        case .contribution: "arrow.down.to.line"
        case .expense: "cart"
        case .settleUp: "checkmark.seal"
        }
    }

    private var title: String {
        switch item.kind {
        case .contribution(let contribution):
            return "Взнос · \(name(contribution.memberID))"
        case .expense(let expense):
            return expense.title
        case .settleUp:
            return "Расчёт"
        }
    }

    private var subtitle: String {
        let day = item.day.dayMonth
        switch item.kind {
        case .contribution:
            return day
        case .expense(let expense):
            let settled = expense.isSettled ? " · рассчитались" : ""
            return "\(day) · платил(а) \(name(expense.payerID)) · \(splitText(expense.split))\(settled)"
        case .settleUp(let record):
            return "\(day) · \(record.transfers.count) \(OrbitPlural.form(record.transfers.count, one: "перевод", few: "перевода", many: "переводов"))"
        }
    }

    private var amount: Money? {
        switch item.kind {
        case .contribution(let contribution): contribution.amount
        case .expense(let expense): expense.amount
        case .settleUp: nil
        }
    }

    private var isSettledExpense: Bool {
        if case .expense(let expense) = item.kind { return expense.isSettled }
        return false
    }

    private func name(_ id: UUID) -> String {
        guard let member = group.member(id) else { return "?" }
        return member.isMe ? "вы" : member.name
    }

    private func splitText(_ split: ExpenseSplit) -> String {
        switch split {
        case .equal: "поровну"
        case .shares: "долями"
        case .exact: "точными суммами"
        }
    }
}

// MARK: - Avatars

/// Initials on a colored circle — no photos (F05 AC7).
struct MemberAvatar: View {
    let member: GroupMember
    var size: CGFloat = 32

    var body: some View {
        Text(member.initials)
            .font(.system(size: size * 0.38, weight: .bold, design: .rounded))
            .foregroundStyle(Self.textColor(for: member))
            .frame(width: size, height: size)
            .background(Self.color(for: member), in: Circle())
            .accessibilityHidden(true)
    }

    /// Ink with lime for "me", then blue, violet, slate — all with ink text (contrast ≥ 4.5).
    static func color(for member: GroupMember) -> Color {
        if member.isMe { return OrbitStage.background }
        let palette: [UInt32] = [OrbitPalette.orbitBlue, OrbitPalette.softViolet, OrbitPalette.mutedSlate]
        return .orbitFixed(palette[(max(member.order, 1) - 1) % palette.count])
    }

    static func textColor(for member: GroupMember) -> Color {
        member.isMe ? OrbitStage.accent : .orbitFixed(OrbitPalette.orbitInk)
    }
}

struct MemberAvatarStack: View {
    let members: [GroupMember]
    var size: CGFloat = 28

    var body: some View {
        HStack(spacing: -size * 0.3) {
            ForEach(members.prefix(4)) { member in
                MemberAvatar(member: member, size: size)
                    .overlay(Circle().strokeBorder(Color.orbitSurface, lineWidth: 2))
            }
            if members.count > 4 {
                Text("+\(members.count - 4)")
                    .font(.system(size: size * 0.38, weight: .bold))
                    .frame(width: size, height: size)
                    .background(.orbitSurfaceSecondary, in: Circle())
            }
        }
        .accessibilityElement()
        .accessibilityLabel(members.map(\.name).joined(separator: ", "))
    }
}

extension SharedError {
    var message: String {
        switch self {
        case .groupNotFound: "Группа не найдена."
        case .memberNotFound: "Участник не найден."
        case .emptyTitle: "Введите название."
        case .nonPositiveAmount: "Введите сумму больше нуля."
        case .currencyMismatch: "Сумма должна быть в валюте группы."
        case .sharesUnbalanced(let remaining): "Доли должны давать 100%. Не распределено \(PercentText.string(remaining))."
        case .exactUnbalanced(let remaining): "Суммы должны совпасть с расходом. Не распределено \(remaining.formatted())."
        case .insufficientFunds(let available): "В «Свободных» только \(available.formatted())."
        case .nothingToSettle: "Все уже в расчёте."
        }
    }
}

#Preview("Shared · Istanbul") {
    NavigationStack {
        SharedSpaceDetailView(groupID: DemoIDs.istanbulGroup)
    }
    .environment(AppModel.preview())
}
