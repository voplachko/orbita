import Foundation
import Observation
import SwiftUI
import OrbitaEngine

enum AppTab: Hashable {
    case home, spaces, timeline, profile
}

enum AppAppearance: String, CaseIterable, Identifiable, Codable {
    case system, light, dark

    var id: Self { self }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var title: String {
        switch self {
        case .system: "Как в системе"
        case .light: "Светлая"
        case .dark: "Тёмная"
        }
    }
}

/// The single source of truth for the app (Docs/07_AI_CODING_RULES.md §3).
///
/// Owns the `FinancialSnapshot`, recalculates every derived value after each
/// change and persists the snapshot. Views read it via `@Environment(AppModel.self)`.
@Observable
final class AppModel {
    // MARK: State

    private(set) var snapshot: FinancialSnapshot
    private(set) var safeToSpend: SafeToSpendResult
    private(set) var projection: ProjectionResult
    private(set) var scenario: DemoScenario

    /// Shown on the Hero card for a moment after Safe to Spend changes.
    private(set) var stsDelta: StsDelta?

    var selectedTab: AppTab = .home
    var appearance: AppAppearance {
        didSet { preferences.appearance = appearance }
    }

    /// The onboarding replaces the app until the user picks how to start.
    var showsOnboarding: Bool

    /// The "how to read Orbita" card on Home, until dismissed.
    var showsWelcomeTips: Bool { !preferences.tipsDismissed }

    /// True after "Ввести свои цифры" in the onboarding.
    var usesOwnData: Bool { preferences.usesOwnData }

    /// Demo persona or the name entered in the onboarding (may be empty).
    var userName: String {
        preferences.usesOwnData ? (preferences.userName ?? "") : "Алия"
    }

    // MARK: Dependencies

    private let store: SnapshotStore?
    private var preferences: Preferences
    private let sts = SafeToSpendCalculator()
    private let projector = ProjectionEngine()
    private var deltaTask: Task<Void, Never>?

    // MARK: Init

    /// - Parameters:
    ///   - store: nil keeps everything in memory (previews, tests).
    ///   - launchScenario: forces a demo scenario, e.g. from `-demoScenario overspent`.
    init(store: SnapshotStore? = SnapshotStore(), launchScenario: DemoScenario? = nil) {
        self.store = store
        if LaunchArguments.resetState {
            Preferences.reset()
            store?.delete()
        }
        let preferences = Preferences.load()
        self.preferences = preferences
        self.appearance = preferences.appearance
        self.showsOnboarding = !(preferences.hasCompletedOnboarding || launchScenario != nil || LaunchArguments.skipOnboarding)

        let scenario = launchScenario ?? preferences.scenario
        let snapshot: FinancialSnapshot
        if launchScenario == nil, let saved = store?.load() {
            snapshot = saved
        } else {
            snapshot = DemoData.snapshot(scenario, today: preferences.demoToday)
        }

        self.scenario = scenario
        self.snapshot = snapshot
        self.safeToSpend = SafeToSpendCalculator().calculate(snapshot)
        self.projection = ProjectionEngine().project(snapshot)
    }

    static func preview(_ scenario: DemoScenario = .default) -> AppModel {
        AppModel(store: nil, launchScenario: scenario)
    }

    // MARK: Derived

    var today: CalendarDay { snapshot.today }

    /// Personal Spaces in display order.
    var spaces: [Space] {
        snapshot.spaces.sorted { ($0.sortOrder, $0.name) < ($1.sortOrder, $1.name) }
    }

    func homeEquivalent(of space: Space) -> Money {
        snapshot.toHome(space.balance)
    }

    /// The next timeline events, starting today (the projection starts today).
    func upcomingEvents(limit: Int = 3) -> [TimelineEvent] {
        Array(projection.events.prefix(limit))
    }

    // MARK: Mutations

    /// The only way to change money data: mutate, recalculate, persist, show the delta.
    func update(_ change: (inout FinancialSnapshot) -> Void) {
        var next = snapshot
        change(&next)
        apply(next)
    }

    /// Switches demo scenario and resets data (Profile → Demo).
    func loadScenario(_ scenario: DemoScenario) {
        self.scenario = scenario
        preferences.scenario = scenario
        preferences.usesOwnData = false
        apply(DemoData.snapshot(scenario, today: preferences.demoToday))
    }

    /// Moves "today" for the demo and regenerates data for that day.
    func setDemoToday(_ day: CalendarDay) {
        preferences.demoToday = day
        apply(DemoData.snapshot(scenario, today: day))
    }

    func resetDemo() {
        preferences.demoToday = DemoData.anchorDay
        loadScenario(.default)
    }

    var demoToday: CalendarDay { preferences.demoToday }

    // MARK: Onboarding

    /// "Посмотреть на примере": Aliya's demo on the anchor day.
    func startWithDemo() {
        preferences.hasCompletedOnboarding = true
        preferences.demoToday = DemoData.anchorDay
        loadScenario(.default)
        finishOnboarding()
    }

    /// "Ввести свои цифры": a minimal real starting point for today.
    func startWithOwnData(_ input: StarterInput, name: String) {
        preferences.hasCompletedOnboarding = true
        preferences.usesOwnData = true
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        preferences.userName = trimmed.isEmpty ? nil : trimmed
        apply(StarterData.snapshot(input, today: SystemDayClock().today))
        finishOnboarding()
    }

    /// Haptic signature of the launch animation (Профиль → Внешний вид).
    var launchHapticsEnabled: Bool {
        get { !preferences.launchHapticsDisabled }
        set { preferences.launchHapticsDisabled = !newValue }
    }

    // MARK: Deep links

    /// Set by `open(_:)`, consumed by the screen that handles it.
    var pendingDeepLink: DeepLink?

    /// orbita://… — switches tab and leaves the rest to the destination screen.
    func open(_ url: URL) {
        guard let link = DeepLink(url: url, homeCurrency: snapshot.homeCurrency) else { return }
        if showsOnboarding { return }
        selectedTab = link.tab
        pendingDeepLink = link
    }

    /// Returns the pending link if `accept` says this screen handles it, and clears it.
    func consumeDeepLink(where accept: (DeepLink) -> Bool) -> DeepLink? {
        guard let link = pendingDeepLink, accept(link) else { return nil }
        pendingDeepLink = nil
        return link
    }

    func replayOnboarding() {
        showsOnboarding = true
    }

    func dismissWelcomeTips() {
        preferences.tipsDismissed = true
    }

    private func finishOnboarding() {
        deltaTask?.cancel()
        stsDelta = nil
        selectedTab = .home
        showsOnboarding = false
    }

    // MARK: Borderless Planner (F06)

    func createTravelSpace(_ budget: TripBudget, name: String) throws {
        try perform { try TripPlanner.createTravelSpace(budget, name: name, in: $0) }
    }

    // MARK: Spaces (F01)

    func space(_ id: UUID) -> Space? {
        snapshot.space(id)
    }

    func goalPlan(for space: Space) -> GoalPlan? {
        GoalPlanner.plan(for: space, in: snapshot)
    }

    func rule(for spaceID: UUID) -> AllocationRule? {
        snapshot.rules.first { $0.spaceID == spaceID }
    }

    var orderedRules: [AllocationRule] {
        AllocationRuleOperations.orderedRules(in: snapshot)
    }

    /// Runs an engine operation on the current snapshot and applies the result.
    /// Throws the engine's `SpaceError` for the UI to show.
    func perform(_ operation: (FinancialSnapshot) throws -> FinancialSnapshot) throws {
        apply(try operation(snapshot))
    }

    func quote(amount: Money, from sourceID: UUID, to destinationID: UUID) throws -> TransferQuote {
        try SpaceOperations.quote(amount: amount, from: sourceID, to: destinationID, in: snapshot)
    }

    func transfer(amount: Money, from sourceID: UUID, to destinationID: UUID) throws {
        try perform { try SpaceOperations.transfer(amount: amount, from: sourceID, to: destinationID, in: $0) }
    }

    @discardableResult
    func createSpace(_ draft: SpaceDraft) throws -> UUID {
        let id = UUID()
        try perform { try SpaceOperations.create(draft, id: id, in: $0) }
        return id
    }

    func updateSpace(_ id: UUID, name: String, symbol: String, target: Money?, targetDate: CalendarDay?) throws {
        try perform {
            try SpaceOperations.update(id, name: name, symbol: symbol, target: target, targetDate: targetDate, in: $0)
        }
    }

    func deleteSpace(_ id: UUID, moveRemainderTo destinationID: UUID?) throws {
        try perform { try SpaceOperations.delete(id, moveRemainderTo: destinationID, in: $0) }
    }

    func setRule(_ kind: AllocationKind?, for spaceID: UUID) throws {
        try perform { try AllocationRuleOperations.setRule(kind, for: spaceID, in: $0) }
    }

    func reorderRules(_ ruleIDs: [UUID]) {
        update { $0 = AllocationRuleOperations.reorder(ruleIDs, in: $0) }
    }

    // MARK: Shared Spaces (F05)

    func sharedGroup(_ id: UUID) -> SharedGroup? {
        SharedOperations.group(id, in: snapshot)
    }

    func sharedGroup(forSpace spaceID: UUID) -> SharedGroup? {
        SharedOperations.group(forSpace: spaceID, in: snapshot)
    }

    /// Throws `SharedError`.
    func addContribution(groupID: UUID, memberID: UUID, amount: Money) throws {
        try perform { try SharedOperations.addContribution(groupID: groupID, memberID: memberID, amount: amount, in: $0) }
    }

    /// Throws `SharedError`.
    func addExpense(groupID: UUID, title: String, payerID: UUID, amount: Money, split: ExpenseSplit) throws {
        try perform {
            try SharedOperations.addExpense(groupID: groupID, title: title, payerID: payerID, amount: amount, split: split, in: $0)
        }
    }

    func settleUp(groupID: UUID) throws {
        try perform { try SharedOperations.settleUp(groupID: groupID, in: $0) }
    }

    // MARK: Can I Afford It (F03)

    func affordability(title: String, price: Money, savingMonths: Int) -> AffordabilityResult {
        AffordabilityEngine().evaluate(title: title, price: price, savingMonths: savingMonths, in: snapshot)
    }

    /// Adds a planned purchase from free money. Throws `PurchaseError`.
    func planPurchase(name: String, amount: Money, on day: CalendarDay) throws {
        try perform { try PurchaseOperations.add(name: name, amount: amount, on: day, in: $0) }
    }

    func movePurchase(_ id: UUID, to day: CalendarDay) throws {
        try perform { try PurchaseOperations.move(id, to: day, in: $0) }
    }

    func removePurchase(_ id: UUID) throws {
        try perform { try PurchaseOperations.remove(id, in: $0) }
    }

    private func apply(_ next: FinancialSnapshot) {
        let previous = safeToSpend.amount
        snapshot = next
        safeToSpend = sts.calculate(next)
        projection = projector.project(next)
        store?.save(next)
        showDelta(from: previous, to: safeToSpend.amount)
    }

    private func showDelta(from: Money, to: Money) {
        guard from.currency == to.currency, from != to else { return }
        deltaTask?.cancel()
        stsDelta = StsDelta(from: from, to: to)
        deltaTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.5))
            guard !Task.isCancelled else { return }
            self?.stsDelta = nil
        }
    }
}

// MARK: - Preferences

/// Small settings in UserDefaults. Money data lives in `SnapshotStore`.
struct Preferences {
    var scenario: DemoScenario {
        didSet { UserDefaults.standard.set(scenario.rawValue, forKey: Keys.scenario) }
    }
    var demoToday: CalendarDay {
        didSet { UserDefaults.standard.set(demoToday.iso, forKey: Keys.demoToday) }
    }
    var appearance: AppAppearance {
        didSet { UserDefaults.standard.set(appearance.rawValue, forKey: Keys.appearance) }
    }
    var hasCompletedOnboarding: Bool {
        didSet { UserDefaults.standard.set(hasCompletedOnboarding, forKey: Keys.onboarding) }
    }
    var usesOwnData: Bool {
        didSet { UserDefaults.standard.set(usesOwnData, forKey: Keys.ownData) }
    }
    var userName: String? {
        didSet { UserDefaults.standard.set(userName, forKey: Keys.userName) }
    }
    var launchHapticsDisabled: Bool {
        didSet { UserDefaults.standard.set(launchHapticsDisabled, forKey: Keys.launchHaptics) }
    }
    var tipsDismissed: Bool {
        didSet { UserDefaults.standard.set(tipsDismissed, forKey: Keys.tips) }
    }

    private enum Keys {
        static let scenario = "demoScenario"
        static let demoToday = "demoToday"
        static let appearance = "appearance"
        static let onboarding = "onboardingCompleted"
        static let ownData = "usesOwnData"
        static let userName = "userName"
        static let tips = "welcomeTipsDismissed"
        static let launchHaptics = "launchHapticsDisabled"
        static let all = [scenario, demoToday, appearance, onboarding, ownData, userName, tips, launchHaptics]
    }

    static func load() -> Preferences {
        let defaults = UserDefaults.standard
        return Preferences(
            scenario: defaults.string(forKey: Keys.scenario).flatMap(DemoScenario.init(rawValue:)) ?? .default,
            demoToday: defaults.string(forKey: Keys.demoToday).flatMap(CalendarDay.init(iso:)) ?? DemoData.anchorDay,
            appearance: defaults.string(forKey: Keys.appearance).flatMap(AppAppearance.init(rawValue:)) ?? .system,
            hasCompletedOnboarding: defaults.bool(forKey: Keys.onboarding),
            usesOwnData: defaults.bool(forKey: Keys.ownData),
            userName: defaults.string(forKey: Keys.userName),
            launchHapticsDisabled: defaults.bool(forKey: Keys.launchHaptics),
            tipsDismissed: defaults.bool(forKey: Keys.tips)
        )
    }

    /// Forgets everything (UI tests: `-resetState`).
    static func reset() {
        for key in Keys.all {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
}
