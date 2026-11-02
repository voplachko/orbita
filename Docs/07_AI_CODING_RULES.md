# 07 · AI Coding Rules

Правила для любого coding agent, работающего над Orbita. Читать до первой строки кода. При конфликте с привычками агента правы эти правила.

## 1. Фактическая конфигурация проекта

Взято из `Orbita.xcodeproj` (на 28.10.2026):

| Параметр | Значение |
|---|---|
| Deployment target | iOS 27.0 |
| Устройства | iPhone + iPad (`TARGETED_DEVICE_FAMILY = 1,2`) — **MVP оптимизируем под iPhone**, iPad должен просто корректно работать |
| Swift language mode | app target 5.0; `OrbitaKit` — Swift 6 (`swift-tools-version: 6.0`) |
| Default actor isolation | `MainActor` |
| Группы | file-system synchronized (новые файлы в `Orbita/` подхватываются автоматически) |
| Bundle ID | `com.voplachko.Orbita` |

Папка `Docs/` лежит вне `Orbita/` и в таргет не попадает. Так и должно быть.

## 2. Архитектура

```
Orbita/                         ← app target (UI, навигация, композиция)
├── App/                        OrbitaApp, AppRouter, DeepLinkHandler
├── DesignSystem/
│   ├── Tokens/                 Colors, Typography, Spacing, Radius, Motion
│   └── Components/             OrbitButton, MoneyText, HeroBalanceCard, ...
├── Features/
│   ├── Onboarding/
│   ├── Home/
│   ├── SafeToSpend/
│   ├── Spaces/
│   ├── CanIAffordIt/
│   ├── Timeline/
│   ├── SharedSpaces/
│   ├── BorderlessPlanner/
│   └── Profile/
├── Persistence/                SnapshotStore: FinancialSnapshot ↔ JSON в Application Support
└── Resources/Assets.xcassets

Packages/OrbitaKit/             ← локальный Swift Package
├── Sources/OrbitaEngine/       модели, калькуляторы, демо-данные (без UI, без хранения)
└── Tests/OrbitaEngineTests/    golden tests из 05_MOCK_ENGINE.md §7
```

**Слои и зависимости (строго в одну сторону):**
`Features → DesignSystem, Persistence, OrbitaEngine` · `Persistence → OrbitaEngine` · `OrbitaEngine → Foundation`.

Фича не импортирует другую фичу. Общее поднимается в DesignSystem или Engine.

## 3. Состояние и данные

- `@Observable` модели, никаких `ObservableObject` / `@Published`.
- Один корневой `AppModel` (`@Observable`, MainActor по умолчанию) владеет `FinancialSnapshot`. Все изменения денег идут через `model.update { snapshot in … }`: он пересчитывает `safeToSpend` и `projection`, сохраняет снимок и показывает DeltaBadge.
- Хранение — `SnapshotStore`: весь снимок одним JSON-файлом (типы движка уже `Codable`). Выбрано вместо SwiftData сознательно: для прототипа без миграций и синхронизации это проще и надёжнее. Повреждённый или устаревший файл игнорируется, и загружаются демо-данные.
- Экраны получают зависимости через `@Environment(AppModel.self)`. Не синглтоны.
- Расчёты движка синхронные и быстрые (90 дней × десятки событий). Не прятать их в `Task` без причины.
- Время: протокол `DayClock` в Engine; в приложении `SystemDayClock` или `FixedDayClock` (дата из Профиль → Демо).

## 4. Навигация

- `TabView` с `Tab(...)` API. В каждой вкладке `NavigationStack(path:)` с `enum Route: Hashable`.
- Модальные потоки описаны `enum Sheet: Identifiable` в `AppRouter`.
- Deep links (`04_SCREEN_MAP.md` §5) маппятся в Route или Sheet в одном месте — `DeepLinkHandler`.

## 5. SwiftUI-правила

- View ≤ ~150 строк. Больше — выносить подвью в `private struct` в том же файле или отдельный файл.
- **Никаких хардкодных цветов, шрифтов, отступов.** Только токены: `.foregroundStyle(.orbitTextPrimary)`, `.orbitFont(.sectionTitle)`, `.padding(OrbitSpacing.m)`, `.orbitCard()`.
- Проект включает `MEMBER_IMPORT_VISIBILITY`: в каждом файле, где используются типы или методы движка, нужен `import OrbitaEngine`.
- Суммы показываются **только** через `MoneyText`. Ручной `Text("\(amount) ₸")` запрещён.
- Форматирование денег — `Decimal.FormatStyle.Currency` с локалью пользователя, обёрнутое в `Money.formatted(...)` в Engine.
- Анимации — только через `Motion`-токены, которые сами учитывают Reduce Motion.
- Каждый экран и компонент имеет `#Preview`: светлая тема, тёмная тема, `.dynamicTypeSize(.accessibility3)`, и для экранов — состояния из `05 §6` (`overspent`, `fresh`...).
- Строки пишем по-русски прямо в `Text("…")`: Xcode сам собирает их в String Catalog (`SWIFT_EMIT_LOC_STRINGS = YES`). Английская локализация — после MVP.
- `accessibilityLabel` для каждой суммы и каждой иконки-кнопки (см. `03` §8).
- Минимальная область нажатия 44 × 44.
- Индикаторы прокрутки скрыты везде: глобально `.scrollIndicators(.hidden)` в `OrbitaApp` и явно `ScrollView(.vertical, showsIndicators: false)` / `.scrollIndicators(.hidden)` у каждого скролла (чтобы и превью выглядели так же).
- SF Symbols — только через `Image(systemName:)`, имена из `03` §6.

## 6. Деньги и вычисления

- `Decimal`, а не `Double`. `Money + Money` с разной валютой — `precondition` failure.
- Округление: в расчётах — полная точность; в UI — по правилам `03` §2; при конвертации — `.bankers` (`05` §3).
- Никаких случайных чисел в движке. Демо-история генерируется детерминированно от seed.
- Любое новое число на экране должно иметь `breakdown` в результате движка.

## 7. Тесты

- **Engine:** Swift Testing (`import Testing`, `@Test`, `#expect`). Обязательны все golden tests из `05 §7` — точное совпадение.
- Edge cases из `02 §5` — отдельные тесты на каждую строку таблицы.
- **UI:** XCUITest на демо-маршрут из `02 §4` (через deep links и `-demoScenario default` launch argument). Минимум: STS виден и равен «180 000 ₸», сценарий MacBook выдаёт три карточки с правильными вердиктами.
- Тест-предикаты по `accessibilityIdentifier`, а не по тексту.

## 8. Definition of Done для фичи

- [ ] Все acceptance criteria из `Features/F0X_*.md` выполнены.
- [ ] Golden tests и тесты edge cases зелёные.
- [ ] Превью: light, dark, AX3, все состояния.
- [ ] VoiceOver: экран проходится, все суммы читаются словами.
- [ ] Reduce Motion: нет масштабов и перемещений.
- [ ] Нет хардкодных цветов и шрифтов (`grep` по `Color(red:`, `.font(.system(size:` вне `Tokens/`).
- [ ] Нет предупреждений компилятора.
- [ ] Документ фичи обновлён, если поведение изменилось.

## 9. Порядок реализации

| Шаг | Что | Зависит от |
|---|---|---|
| 1 ✅ | `OrbitaKit`: Money, CalendarDay, модели, RateTable, демо-данные (все сценарии) | — |
| 2 ✅ | Engine: SafeToSpend + Projection + golden tests 7.1–7.3 + edge cases 7.7 | 1 |
| 3 ✅ | DesignSystem: токены + `MoneyText`, `OrbitButton`, `HeroBalanceCard`, `SpaceCard`, `BreakdownRow`, `DeltaBadge`, `InlineBanner`, `GoalProgressRing`, `EmptyStateView`, `OrbitIllustration` | — |
| 4 ✅ | Persistence (JSON) + AppModel + демо-сценарии + подключение `OrbitaKit` к таргету | 1 |
| 5 ✅ | Home + SafeToSpendDetail (F02); вкладки Spaces и Timeline пока только для чтения | 2, 3, 4 |
| 6 ✅ | Spaces: список, детали, создание, перевод, правила дохода (F01) | 5 |
| 7 ✅ | Engine: Affordability + golden 7.4 → CanIAffordIt UI (F03) | 6 |
| 8 ✅ | Timeline + drag + golden 7.2 (F04) | 7 |
| 9 ✅ | Shared Spaces + golden 7.5 (F05) | 6 |
| 10 ✅ | Borderless Planner + golden 7.6 (F06) | 6 |
| 11 ✅ | Onboarding, launch storyboard + сплэш с Core Haptics, иконка, deep links, UI-тесты демо-маршрута (`OrbitaUITests`) | всё |

Шаги 3 и 1–2 можно делать параллельно.

## 10. Чего не делать

- Не добавлять сторонние зависимости без явного решения в этом документе. Сейчас разрешено: ничего (Swift Charts, Swift Testing — системные).
- Не делать сетевых запросов. Вообще.
- Не придумывать фичи, которых нет в `Features/`.
- Не «улучшать» формулы движка. Если формула кажется неправильной, записать в «Открытые вопросы» и спросить.
- Не использовать `UIKit`, если задачу можно решить в SwiftUI.
- Не писать AI-чатбот, «советы» или мотивационные тексты, которых нет в спеке.
