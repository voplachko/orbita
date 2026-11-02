import XCTest

/// The demo route from Docs/02_FEATURE_SPEC.md §4, end to end.
///
/// Launch arguments:
/// - `-skipOnboarding` — no splash, straight to the app
/// - `-demoScenario <name>` — default | overspent | noIncome | fresh | goalReached
/// - `-resetState` — forget preferences and saved data (first-launch experience)
@MainActor
final class DemoRouteUITests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    private func launch(_ arguments: [String] = ["-skipOnboarding", "-demoScenario", "default"]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
        return app
    }

    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func text(containing fragment: String, in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", fragment)).firstMatch
    }

    // MARK: Onboarding

    func testFirstLaunchShowsOnboardingThenDemo() {
        let app = launch(["-resetState"])

        let next = app.buttons["onboarding.next"]
        XCTAssertTrue(next.waitForExistence(timeout: 10), "Onboarding should appear after the splash")
        next.tap() // «Деньги по назначению» → «Сколько можно потратить»
        next.tap() // → «Будущее, вместе и в любой валюте»
        next.tap() // «Начать» → выбор

        let demo = app.buttons["onboarding.demo"]
        XCTAssertTrue(demo.waitForExistence(timeout: 3))
        demo.tap()

        XCTAssertTrue(app.buttons["hero.safeToSpend"].waitForExistence(timeout: 5))
    }

    // MARK: Safe to Spend (golden 7.1)

    func testHomeShowsSafeToSpend() {
        let app = launch()
        let hero = app.buttons["hero.safeToSpend"]
        XCTAssertTrue(hero.waitForExistence(timeout: 5))
        XCTAssertTrue(hero.label.contains("сто восемьдесят тысяч тенге"), hero.label)
        XCTAssertTrue(hero.label.contains("пятнадцать тысяч"), hero.label)
    }

    func testSafeToSpendReceiptOpens() {
        let app = launch()
        let hero = app.buttons["hero.safeToSpend"]
        XCTAssertTrue(hero.waitForExistence(timeout: 5))
        hero.tap()
        XCTAssertTrue(element("sts.receipt", in: app).waitForExistence(timeout: 3))
        XCTAssertTrue(text(containing: "Свободные деньги", in: app).exists)
    }

    func testOverspentScenario() {
        let app = launch(["-skipOnboarding", "-demoScenario", "overspent"])
        let hero = app.buttons["hero.safeToSpend"]
        XCTAssertTrue(hero.waitForExistence(timeout: 5))
        XCTAssertTrue(hero.label.contains("Перерасход"), hero.label)
    }

    // MARK: Can I Afford It (golden 7.4)

    func testMacBookScenarios() {
        let app = launch()
        let afford = app.buttons["home.afford"]
        XCTAssertTrue(afford.waitForExistence(timeout: 5))
        afford.tap()

        let title = app.textFields["afford.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 3))
        title.tap()
        title.typeText("MacBook")

        let amount = app.textFields["afford.amount"]
        amount.tap()
        amount.typeText("600000")

        app.buttons["Рассчитать"].tap()

        XCTAssertTrue(text(containing: "Накопить за 3 месяца", in: app).waitForExistence(timeout: 3))
        XCTAssertTrue(text(containing: "420", in: app).exists, "A: не хватает 420 000 ₸")
        XCTAssertTrue(text(containing: "175", in: app).exists, "B: не хватает 175 000 ₸")
        XCTAssertTrue(text(containing: "6\u{202F}300", in: app).exists, "C: 6 300 ₸ в день")
    }

    // MARK: Deep links

    func testDeepLinkPrefillsAfford() {
        let app = launch()
        XCTAssertTrue(app.buttons["hero.safeToSpend"].waitForExistence(timeout: 5))

        app.open(URL(string: "orbita://afford?amount=600000&title=MacBook")!)

        let amount = app.textFields["afford.amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        XCTAssertEqual(amount.value as? String, "600000")
    }

    func testDeepLinkOpensPlanner() {
        let app = launch()
        XCTAssertTrue(app.buttons["hero.safeToSpend"].waitForExistence(timeout: 5))

        app.open(URL(string: "orbita://planner")!)
        XCTAssertTrue(app.navigationBars["Поездка"].waitForExistence(timeout: 5))
        XCTAssertTrue(text(containing: "36\u{202F}960", in: app).waitForExistence(timeout: 3), "Стамбул, комфорт, 6 дней")
    }
}
