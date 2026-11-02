import Foundation
import Observation
import OrbitaEngine

/// Drag of a planned purchase along the timeline with a live preview (F04 AC4–AC7).
///
/// While dragging, the purchase is moved on a copy of the snapshot and the
/// projection and Safe to Spend are recalculated only when the target day
/// changes — not on every pixel.
@Observable
final class TimelineDragController {
    struct Drag: Equatable {
        let purchaseID: UUID
        let originDay: CalendarDay
        var targetDay: CalendarDay
        /// Horizontal finger offset, points.
        var translation: CGFloat
    }

    private(set) var drag: Drag?
    private(set) var previewSafeToSpend: SafeToSpendResult?
    private(set) var previewProjection: ProjectionResult?
    /// Changes every time the target crosses an income day — drives the selection haptic.
    private(set) var incomeCrossings = 0

    private let sts = SafeToSpendCalculator()
    private let projector = ProjectionEngine()

    var isDragging: Bool { drag != nil }

    func begin(_ purchase: PlannedPurchase) {
        drag = Drag(purchaseID: purchase.id, originDay: purchase.date, targetDay: purchase.date, translation: 0)
        previewSafeToSpend = nil
        previewProjection = nil
    }

    /// - Parameters:
    ///   - translation: horizontal finger offset since the drag started.
    ///   - dayWidth: width of one day column.
    ///   - base: the current snapshot (unchanged).
    func update(translation: CGFloat, dayWidth: CGFloat, base: FinancialSnapshot) {
        guard var current = drag, dayWidth > 0 else { return }
        current.translation = translation

        let offset = Int((translation / dayWidth).rounded())
        let first = base.today
        let last = base.today.adding(days: base.settings.projectionHorizonDays - 1)
        let target = min(max(current.originDay.adding(days: offset), first), last)

        if target != current.targetDay {
            if crossesIncome(from: current.targetDay, to: target, in: base) {
                incomeCrossings += 1
            }
            current.targetDay = target
            recalculate(current, base: base)
        }
        drag = current
    }

    /// Ends the drag and returns where the purchase should go (nil if nothing changed).
    func end() -> Drag? {
        defer { cancel() }
        guard let drag, drag.targetDay != drag.originDay else { return nil }
        return drag
    }

    func cancel() {
        drag = nil
        previewSafeToSpend = nil
        previewProjection = nil
    }

    // MARK: Private

    private func recalculate(_ drag: Drag, base: FinancialSnapshot) {
        guard drag.targetDay != drag.originDay,
              let moved = try? PurchaseOperations.move(drag.purchaseID, to: drag.targetDay, in: base)
        else {
            previewSafeToSpend = nil
            previewProjection = nil
            return
        }
        previewSafeToSpend = sts.calculate(moved)
        previewProjection = projector.project(moved)
    }

    private func crossesIncome(from: CalendarDay, to: CalendarDay, in snapshot: FinancialSnapshot) -> Bool {
        let range = from < to ? from.adding(days: 1)..<to.adding(days: 1) : to..<from
        return snapshot.confirmedIncomes.contains { !$0.schedule.occurrences(in: range).isEmpty }
    }
}
