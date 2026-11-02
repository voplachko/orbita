import Foundation
import OrbitaEngine

/// orbita:// links (Docs/04_SCREEN_MAP.md §5). Used by demos and UI tests.
///
/// | Link | Opens |
/// |---|---|
/// | `orbita://home` | Главная |
/// | `orbita://sts` | Расчёт Safe to Spend |
/// | `orbita://afford?amount=600000&title=MacBook` | «Хочу купить» с заполненными полями |
/// | `orbita://planner` | Borderless Planner |
/// | `orbita://spaces` | Вкладка Spaces |
/// | `orbita://space/<uuid>` | Конкретный Space |
/// | `orbita://timeline` | Timeline |
/// | `orbita://profile` | Профиль |
enum DeepLink: Equatable {
    case home
    case safeToSpend
    case afford(title: String, amount: Money?)
    case planner
    case spaces
    case space(UUID)
    case timeline
    case profile

    static let scheme = "orbita"

    init?(url: URL, homeCurrency: CurrencyCode) {
        guard url.scheme?.lowercased() == Self.scheme else { return nil }
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let query = Dictionary(
            (components?.queryItems ?? []).compactMap { item in item.value.map { (item.name, $0) } },
            uniquingKeysWith: { first, _ in first }
        )
        // orbita://space/<id> — host is "space", the id is the first path component.
        let path = url.pathComponents.filter { $0 != "/" }

        switch url.host?.lowercased() {
        case "home", nil:
            self = .home
        case "sts":
            self = .safeToSpend
        case "afford":
            let amount = query["amount"].flatMap { AmountInput.parse($0, currency: homeCurrency) }
            self = .afford(title: query["title"] ?? "", amount: amount)
        case "planner":
            self = .planner
        case "spaces":
            self = .spaces
        case "space":
            guard let id = path.first.flatMap(UUID.init(uuidString:)) else { return nil }
            self = .space(id)
        case "timeline":
            self = .timeline
        case "profile":
            self = .profile
        default:
            return nil
        }
    }

    var tab: AppTab {
        switch self {
        case .home, .safeToSpend, .afford, .planner: .home
        case .spaces, .space: .spaces
        case .timeline: .timeline
        case .profile: .profile
        }
    }
}
