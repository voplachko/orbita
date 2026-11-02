# OrbitaKit

Детерминированный финансовый движок Orbita: без UI, без SwiftData, без сети.
Спецификация — `Docs/05_MOCK_ENGINE.md`.

## Запуск тестов

```bash
cd Packages/OrbitaKit
swift test
```

Или откройте `Package.swift` в Xcode и нажмите ⌘U.

## Состав

| Модуль | Что внутри |
|---|---|
| `Money/` | `Money`, `CurrencyCode`, `RateTable` (демо-курсы) |
| `Time/` | `CalendarDay`, `Schedule`, `DayClock` |
| `Model/` | `Space`, `Income`, `AllocationRule`, `ScheduledPayment`, `PlannedPurchase`, `Transaction`, `FinancialSnapshot`, `BreakdownLine` |
| `Engine/` | `SafeToSpendCalculator`, `ProjectionEngine`, `AllocationEngine`, `HabitCalculator`, `PeriodCalculator` |
| `Demo/` | `DemoData.snapshot(_:today:)`, `DemoScenario`, `DemoIDs` |

## Пример

```swift
import OrbitaEngine

let snapshot = DemoData.snapshot(.default)
let sts = SafeToSpendCalculator().calculate(snapshot)
sts.amount      // 180 000 KZT
sts.dailyLimit  // 15 000 KZT
sts.breakdown   // строки чека для SafeToSpendDetailView

let forecast = ProjectionEngine().project(snapshot)
forecast.lowestPoint  // 2026-11-08, 36 000 KZT
```

## Подключение к приложению

Xcode → File → Add Package Dependencies… → Add Local… → `Packages/OrbitaKit` → добавить продукт `OrbitaEngine` в таргет `Orbita`. Понадобится на шаге 4 (`07_AI_CODING_RULES.md` §9).
