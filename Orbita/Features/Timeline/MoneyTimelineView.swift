import SwiftUI
import OrbitaEngine

/// Money Timeline (F04): 90-day forecast aligned with a day lane, drag purchases
/// to another day and see the forecast and Safe to Spend change while dragging.
struct MoneyTimelineView: View {
    @Environment(AppModel.self) private var model
    @State private var drag = TimelineDragController()
    @State private var visibleDays = 14
    @State private var selectedEvent: TimelineEvent?
    @State private var showsAddPurchase = false

    static let zoomLevels = [7, 14, 30]
    private let laneHeight: CGFloat = 150
    private let chartHeight: CGFloat = 170

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: OrbitSpacing.l) {
                    summary
                    timelineCard
                    if let day = projection.firstNegativeDay {
                        InlineBanner(
                            kind: .warning,
                            title: "\(day.dayMonth.capitalizedFirstLetter) при текущих тратах (\(projection.habitDailySpend.formatted()) в день) свободные деньги закончатся",
                            message: model.safeToSpend.isOverspent ? nil : "Безопасный лимит сейчас — \(model.safeToSpend.dailyLimit.formatted()) в день."
                        )
                    }
                    eventsList
                }
                .padding(.horizontal, OrbitSpacing.screen)
                .padding(.bottom, OrbitSpacing.xl)
            }
            .background(.orbitBackground)
            .navigationTitle("Timeline")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Запланировать покупку", systemImage: "plus") { showsAddPurchase = true }
                }
            }
            .sheet(item: $selectedEvent) { event in
                EventDetailSheet(event: event)
            }
            .sheet(isPresented: $showsAddPurchase) {
                AddPurchaseSheet()
            }
            .sensoryFeedback(.selection, trigger: drag.incomeCrossings)
        }
    }

    /// The projection shown: a live preview while dragging, otherwise the model's.
    private var projection: ProjectionResult {
        drag.previewProjection ?? model.projection
    }

    private var incomeDays: Set<CalendarDay> {
        Set(model.projection.events.compactMap { (event: TimelineEvent) -> CalendarDay? in
            if case .income = event.kind { return event.day }
            return nil
        })
    }

    // MARK: Summary

    private var summary: some View {
        HStack(alignment: .firstTextBaseline, spacing: OrbitSpacing.xs) {
            VStack(alignment: .leading, spacing: OrbitSpacing.xxs) {
                Text("Минимум за 90 дней")
                    .orbitFont(.caption)
                    .foregroundStyle(.orbitTextSecondary)
                HStack(alignment: .firstTextBaseline, spacing: OrbitSpacing.xs) {
                    MoneyText(money: projection.lowestPoint.free, style: .sectionTitle)
                        .foregroundStyle(projection.lowestPoint.free.isNegative ? Color.orbitCritical : Color.orbitTextPrimary)
                    Text(projection.lowestPoint.day.dayMonth)
                        .orbitFont(.secondary)
                        .foregroundStyle(.orbitTextSecondary)
                }
            }
            Spacer()
            Picker("Масштаб", selection: $visibleDays) {
                ForEach(Self.zoomLevels, id: \.self) { Text("\($0) дн.").tag($0) }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 180)
        }
        .orbitAnimation(.standard, value: projection.lowestPoint.day)
    }

    // MARK: Timeline

    private var timelineCard: some View {
        GeometryReader { proxy in
            let dayWidth = proxy.size.width / CGFloat(visibleDays)
            ScrollView(.horizontal, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    ForecastCanvas(points: projection.points, dayWidth: dayWidth, incomeDays: incomeDays, height: chartHeight)
                    lane(dayWidth: dayWidth)
                }
            }
            .scrollDisabled(drag.isDragging)
        }
        .frame(height: chartHeight + laneHeight)
        .padding(.vertical, OrbitSpacing.s)
        .background(.orbitSurface, in: RoundedRectangle(cornerRadius: OrbitRadius.card, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: OrbitRadius.card, style: .continuous))
        .gesture(
            MagnifyGesture()
                .onEnded { value in zoom(by: value.magnification) }
        )
        .orbitAnimation(.standard, value: visibleDays)
        .accessibilityElement(children: .contain)
    }

    private func lane(dayWidth: CGFloat) -> some View {
        let density = LaneDensity(dayWidth: dayWidth)
        let eventsByDay = Dictionary(grouping: model.projection.events, by: \.day)
        let days = model.projection.points.map(\.day)
        return HStack(spacing: 0) {
            ForEach(days, id: \.self) { day in
                DayColumn(
                    day: day,
                    events: eventsByDay[day] ?? [],
                    width: dayWidth,
                    isToday: day == model.today,
                    isIncomeDay: incomeDays.contains(day),
                    isDropTarget: drag.drag?.targetDay == day && drag.drag?.originDay != day,
                    density: density
                ) { event in
                    AnyView(chip(for: event, density: density, dayWidth: dayWidth))
                }
                .zIndex(drag.drag?.originDay == day ? 1 : 0)
            }
        }
        .frame(height: laneHeight)
    }

    @ViewBuilder
    private func chip(for event: TimelineEvent, density: LaneDensity, dayWidth: CGFloat) -> some View {
        if case .purchase(let purchase) = event.kind {
            let current = drag.drag?.purchaseID == purchase.id ? drag.drag : nil
            EventChip(event: event, density: density, isLifted: current != nil)
                .offset(x: current?.translation ?? 0)
                .overlay(alignment: .top) {
                    if let current {
                        DragPreviewBubble(
                            targetDay: current.targetDay,
                            from: model.safeToSpend.amount,
                            to: drag.previewSafeToSpend?.amount
                        )
                        .offset(x: current.translation, y: -52)
                    }
                }
                .onTapGesture { selectedEvent = event }
                .gesture(dragGesture(for: purchase, dayWidth: dayWidth))
                .accessibilityAddTraits(.isButton)
                .accessibilityHint("Удерживайте и тяните, чтобы перенести")
                .accessibilityAction(named: "Перенести на дату…") { selectedEvent = event }
        } else {
            EventChip(event: event, density: density)
                .onTapGesture { selectedEvent = event }
                .accessibilityAddTraits(.isButton)
        }
    }

    private func dragGesture(for purchase: PlannedPurchase, dayWidth: CGFloat) -> some Gesture {
        LongPressGesture(minimumDuration: 0.25)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .onChanged { value in
                guard case .second(true, let dragValue) = value else { return }
                if !drag.isDragging { drag.begin(purchase) }
                if let dragValue {
                    drag.update(translation: dragValue.translation.width, dayWidth: dayWidth, base: model.snapshot)
                }
            }
            .onEnded { _ in
                guard let result = drag.end() else { return }
                try? model.movePurchase(result.purchaseID, to: result.targetDay)
            }
    }

    private func zoom(by magnification: CGFloat) {
        guard let index = Self.zoomLevels.firstIndex(of: visibleDays) else { return }
        if magnification > 1.15, index > 0 {
            visibleDays = Self.zoomLevels[index - 1]
        } else if magnification < 0.87, index < Self.zoomLevels.count - 1 {
            visibleDays = Self.zoomLevels[index + 1]
        }
    }

    // MARK: Events list

    @ViewBuilder
    private var eventsList: some View {
        let horizon = model.today.adding(days: 30)
        let upcoming = model.projection.events.filter { $0.day < horizon }
        let days = Array(Set(upcoming.map(\.day))).sorted()
        if upcoming.isEmpty {
            EmptyStateView(
                art: .emptySpaces,
                title: "Здесь появится прогноз",
                message: "Добавьте доход и регулярные платежи — Orbita покажет, как будут меняться свободные деньги."
            )
            .frame(maxWidth: .infinity)
        } else {
            VStack(alignment: .leading, spacing: OrbitSpacing.s) {
                SectionHeader(title: "Ближайшие 30 дней")
                ForEach(days, id: \.self) { day in
                    VStack(alignment: .leading, spacing: 0) {
                        Text(day == model.today ? "Сегодня" : day.weekdayDayMonth.capitalizedFirstLetter)
                            .orbitFont(.caption, weight: .semibold)
                            .foregroundStyle(.orbitTextSecondary)
                            .padding(.bottom, OrbitSpacing.xxs)
                        ForEach(upcoming.filter { $0.day == day }) { event in
                            Button {
                                selectedEvent = event
                            } label: {
                                TimelineEventRow(event: event)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .orbitCard(padding: OrbitSpacing.s)
                }
            }
        }
    }
}

#Preview("Timeline") {
    MoneyTimelineView().environment(AppModel.preview())
}

#Preview("Timeline · overspent, dark") {
    MoneyTimelineView()
        .environment(AppModel.preview(.overspent))
        .preferredColorScheme(.dark)
}
