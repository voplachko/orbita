# 05 · Mock Engine

Локальный детерминированный финансовый движок. Без сервера, без случайности, без ИИ. Одинаковые входные данные всегда дают одинаковый результат, поэтому каждую цифру на экране можно проверить тестом.

Движок живёт в отдельном Swift Package `OrbitaKit` (модуль `OrbitaEngine`), не импортирует SwiftUI и покрыт unit-тестами. Это и есть продаваемый актив для сценария White Label.

## 1. Принципы

1. **Деньги — не `Double`.** Тип `Money` хранит `Decimal` и код валюты. Арифметика между разными валютами без явной конвертации запрещена (`precondition`).
2. **Время инжектируется.** Движок никогда не вызывает `Date()`. Всё считается от `DayClock.today` (тип `CalendarDay`, без времени суток), календарь `Asia/Almaty`. Протокол назван `DayClock`, чтобы не конфликтовать со стандартным `Clock`.
2a. **Соглашение о балансах.** `Space.balance` — состояние на начало `today`. Доход сегодняшнего дня уже получен и распределён; платежи и покупки сегодняшнего дня ещё впереди.
3. **Чистые функции.** `SafeToSpendCalculator`, `ProjectionEngine`, `AffordabilityEngine`, `SettlementEngine`, `TripBudgetEngine` — структуры без состояния: `(Snapshot, параметры) → результат`.
4. **Каждый результат объясним.** Результат содержит не только число, но и `breakdown: [BreakdownLine]`, из которого UI строит чек. Строки чека семантические (`BreakdownLine.Kind`), текст для них берётся из String Catalog в приложении.
5. **Курсы — демо.** Фиксированная таблица. Это не реальные курсы, и UI обязан показывать «Демо-курс».

## 2. Модель данных

```swift
struct Money: Hashable, Codable, Sendable {
    var amount: Decimal
    var currency: CurrencyCode          // "KZT", "USD", "EUR", "TRY"
}

struct CalendarDay: Hashable, Comparable, Codable, Sendable { // y-m-d, без времени
    var year: Int; var month: Int; var day: Int
}

enum SpaceKind: String, Codable, Sendable {
    case free          // свободные деньги, входят в STS
    case obligations   // резерв под регулярные платежи
    case savings       // подушка, без даты
    case goal          // цель с суммой и (опц.) датой
    case travel        // поездка, обычно в иностранной валюте
}

struct Space: Identifiable, Codable, Sendable {
    var id: UUID
    var name: String
    var symbol: String                  // SF Symbol
    var kind: SpaceKind
    var balance: Money
    var target: Money?                  // для goal / travel / savings (опц.)
    var targetDate: CalendarDay?
    var isSystem: Bool                  // «Свободные» в домашней валюте: нельзя удалить
    var sharedGroupID: UUID?            // != nil → Shared Space (F05)
    var sortOrder: Int
}

enum Schedule: Codable, Sendable {
    case monthly(day: Int)              // 1...28; 29–31 → последний день месяца
    case everyNDays(Int, anchor: CalendarDay)
    case once(CalendarDay)
}

struct Income: Identifiable, Codable, Sendable {
    var id: UUID; var name: String
    var amount: Money
    var schedule: Schedule
    var isConfirmed: Bool               // false → показывается пунктиром, НЕ участвует в STS
}

enum AllocationKind: Codable, Sendable {
    case topUpTo(Money)                 // пополнить до суммы
    case fixed(Money)                   // фиксированная сумма (может быть в другой валюте → конвертация)
    case percent(Decimal)               // процент от дохода
}

struct AllocationRule: Identifiable, Codable, Sendable {
    var id: UUID; var spaceID: UUID
    var kind: AllocationKind
    var order: Int                      // применяются по возрастанию; остаток → системный Free
}

struct ScheduledPayment: Identifiable, Codable, Sendable {   // обязательства, подписки
    var id: UUID; var name: String; var category: PaymentCategory
    var amount: Money
    var schedule: Schedule
    var sourceSpaceID: UUID
}

struct PlannedPurchase: Identifiable, Codable, Sendable {
    var id: UUID; var name: String
    var amount: Money
    var date: CalendarDay
    var sourceSpaceID: UUID
}

struct Transaction: Identifiable, Codable, Sendable {        // история (демо)
    var id: UUID; var day: CalendarDay
    var amount: Money                   // < 0 — расход
    var spaceID: UUID
    var category: SpendCategory
    var title: String
}

struct FinancialSnapshot: Sendable {     // всё, что нужно для расчёта
    var today: CalendarDay
    var homeCurrency: CurrencyCode
    var spaces: [Space]
    var incomes: [Income]
    var rules: [AllocationRule]
    var payments: [ScheduledPayment]
    var purchases: [PlannedPurchase]
    var history: [Transaction]
    var rates: RateTable
    var settings: EngineSettings
}

struct EngineSettings: Sendable {
    var minimumDailyLimit: Money        // демо: 5 000 ₸ — ниже этого план считается невыполнимым
    var habitWindowDays: Int            // демо: 30 — окно для средней дневной траты
    var projectionHorizonDays: Int      // 90
}
```

Хранение: `FinancialSnapshot` целиком `Codable`; приложение сохраняет его JSON-файлом (`SnapshotStore`). Движок о хранении не знает.

## 3. Курсы (демо)

Базовая валюта таблицы — KZT. **Не реальные курсы**, выбраны для круглых демо-чисел.

| Валюта | 1 единица = ₸ |
|---|---|
| USD | 510.00 |
| EUR | 590.00 |
| TRY | 12.00 |
| KZT | 1 |

Кросс-курс через KZT. Округление после конвертации: банковское (`.bankers`) до минимальной единицы целевой валюты. Конвертированные суммы в UI помечаются «≈».

## 4. Алгоритмы

### 4.1 Следующий доход и период

- `nextIncomeDay` = ближайшая дата **подтверждённого** дохода строго после `today`. Если сегодня день дохода, то он считается уже полученным и распределённым, и берётся следующий.
- Нет подтверждённого дохода → `periodEnd` = последний день текущего месяца + 1.
- `periodDays` = количество дней в `[today, periodEnd)`, сегодня включается. Минимум 1.

### 4.2 Safe to Spend (F02)

```
freeBalance   = Σ balance(Space.kind == .free), каждая → homeCurrency
uncovered     = для каждого Space-источника отдельно:
                  платежи этого Space с датой в [today, periodEnd), по возрастанию даты;
                  покрытие = текущий баланс Space;
                  непокрытый остаток платежа → uncovered
                  (платежи с источником .free покрываются целиком из uncovered)
planned       = Σ PlannedPurchase с источником .free и датой в [today, periodEnd)
raw           = freeBalance − uncovered − planned
safeToSpend   = max(0, raw)
shortfall     = max(0, −raw)
dailyLimit    = floor(safeToSpend / periodDays)  до целой единицы валюты
```

Результат:
```swift
struct SafeToSpendResult { amount, dailyLimit, periodEnd, periodDays, shortfall, breakdown: [BreakdownLine], reserved: [(Space, Money)] }
```

### 4.3 Средняя дневная трата (привычка)

`habitDailySpend` = сумма расходов из Spaces `.free` за последние `habitWindowDays` дней (исключая `today`) ÷ `habitWindowDays`, с округлением вниз до 100 ₸. Используется **только** в прогнозе (Timeline, F03 «после дохода»). В STS не используется.

### 4.4 Прогноз (F04)

Пошагово по дням `d` от `today` до `today + horizon − 1`. Порядок событий внутри дня:

1. Если `d` — день подтверждённого дохода: распределить доход по `rules` (по `order`), остаток → системный Free.
   - `topUpTo(X)`: перевести `max(0, X − balance)`, но не больше остатка дохода.
   - `fixed(X)`: `min(X, остаток)`.
   - `percent(p)`: `min(доход × p, остаток)`.
2. Платежи дня: списать со Space-источника; если там не хватает, остаток списывается с Free.
3. Запланированные покупки дня: списать с источника (аналогично).
4. Конец дня: Free −= `habitDailySpend`.
5. Записать точку `ProjectionPoint(day, free, spaces: [UUID: Money])`.

Free в прогнозе **может уходить ниже нуля**. Это сигнал, а не ошибка. Неподтверждённые доходы в прогноз не входят и показываются отдельно пунктиром.

Результат: `points`, `lowestPoint`, `firstNegativeDay?`, `events: [TimelineEvent]`.

### 4.5 Can I Afford It (F03)

Вход: `price: Money`, `title`, `options: savingMonths ∈ {2, 3, 4, 6}`. Покупка всегда из Free.

**Сценарий A — «Сейчас».**
`available = SafeToSpend.amount`. Если `available ≥ price` → после покупки `newSTS = available − price`, `newDaily = newSTS / periodDays`. Иначе → `.notPossible`, `missing = price − available`.

**Сценарий B — «После ближайшего дохода».**
`available` = Free в прогнозе на `nextIncomeDay` **после распределения дохода и до трат дня** (шаг 1 из 4.4). Покупка в этот день. Вердикт как в A. Новый дневной лимит считается на цикл `[nextIncomeDay, nextNextIncomeDay)`.

**Сценарий C — «Накопить за N месяцев».**
- `monthlySetAside = ceil(price / N)` до 1 000 ₸.
- Создаётся виртуальный Space `.goal` и правило `fixed(monthlySetAside)` с `order` перед остатком в Free.
- `freePerCycle` = доход − все правила (включая новое) − платежи из Free за типичный цикл.
- `newDailyLimit = floor(freePerCycle / cycleDays)`, где `cycleDays` — длина первого полного цикла после `today`.
- `purchaseDay` = день дохода, когда Space цели достигает `price` (N-й доход).
- Текущий STS не меняется (первое отчисление — с ближайшего дохода).

**Вердикты:**

| Вердикт | Условие | UI |
|---|---|---|
| `.comfortable` | возможно и `newDaily ≥ habitDailySpend` | ScenarioCard `.recommended`, positive |
| `.tight` | возможно и `minimumDailyLimit ≤ newDaily < habitDailySpend` | `.possible` + предупреждение «придётся сократить траты до X в день» |
| `.notPossible` | денег не хватает или `newDaily < minimumDailyLimit` | `.notPossible` + «Не хватает X» |

Рекомендуемый сценарий — первый `.comfortable`, иначе первый `.tight`, иначе ни один (UI предлагает увеличить срок).

**Orbita никогда не предлагает взять деньги из Подушки, обязательств или кредита.** Если пользователь хочет, он вручную переводит деньги между Spaces.

### 4.6 Shared Spaces — расчёт долгов (F05)

- Каждый расход: `payer`, `amount`, `split: .equal | .shares([member: Decimal]) | .exact([member: Money])`.
- Чистая позиция участника = заплатил − его доля во всех расходах.
- Минимизация переводов: жадный алгоритм (самый большой должник платит самому большому кредитору, повторять до нуля). Результат детерминирован: при равенстве сумм — по порядку участника в группе (`member.order`; в демо: Алия, Дана, Арман, Тимур).
- Вклады в цель (contributions) учитываются отдельно от расходов и в долги не входят.
- Все суммы группы — в валюте Space. Округление долей: остаток после округления достаётся плательщику.

### 4.7 Бюджет поездки (F06)

```
nights = days − 1
base   = nights × accommodation + days × (food + transport + activities)   // в местной валюте, на 1 человека
buffer = base × 10%
total  = base + buffer
inHome = convert(total, → homeCurrency)
sensitivity = inHome × 0.95 … inHome × 1.05      // «если курс изменится на ±5%»
```

Справочник стоимости — `TripCostTable` (демо, в местной валюте за день на человека, без перелёта):

| Город | Валюта | Стиль | Жильё/ночь | Еда/день | Транспорт/день | Активности/день |
|---|---|---|---|---|---|---|
| Стамбул | TRY | Эконом | 1 500 | 1 000 | 250 | 400 |
| Стамбул | TRY | Комфорт | 3 000 | 1 800 | 400 | 900 |
| Стамбул | TRY | Премиум | 7 500 | 3 500 | 900 | 2 000 |
| Тбилиси | USD | Комфорт | 70 | 40 | 8 | 25 |
| Дубай | USD | Комфорт | 160 | 80 | 25 | 70 |
| Сеул | USD | Комфорт | 110 | 50 | 12 | 40 |

Это демонстрационные оценки, а не рыночные данные. UI подписывает их «Примерная оценка».

## 5. Демо-данные (Алия, 27, Алматы)

`today = 2026-10-28` (меняется в Профиль → Демо). Домашняя валюта KZT.

**Spaces**

| Space | Kind | Валюта | Баланс | Цель |
|---|---|---|---|---|
| Свободные (system) | free | KZT | 180 000 | — |
| Аренда и обязательства | obligations | KZT | 150 000 | — |
| Подушка | savings | KZT | 120 000 | 1 000 000 |
| Стамбул 🇹🇷 (shared) | travel | USD | 1 840 (группа) / 600 (вклад Алии) | 3 200 |

Итого по личным Spaces в ₸: 450 000 ₸. С учётом вклада в Стамбул: ≈ 756 000 ₸.

**Доходы**

| Доход | Сумма | Расписание | Подтверждён |
|---|---|---|---|
| Зарплата | 650 000 ₸ | monthly(9) | да |
| Фриланс | $1 200 | once(2026-11-20) | **нет** (пунктир, не в STS) |

**Правила распределения** (по order)

1. Аренда и обязательства — `topUpTo(150 000 ₸)`
2. Подушка — `fixed(60 000 ₸)`
3. Стамбул — `fixed($100)` → 51 000 ₸
4. Остаток → Свободные

**Платежи** (источник — Аренда и обязательства, итого 150 000 ₸ в месяц)

| Платёж | Сумма | День |
|---|---|---|
| Аренда | 130 000 | 1 |
| Музыка (подписка) | 2 490 | 3 |
| Коммуналка | 15 000 | 5 |
| Облачное хранилище | 990 | 7 |
| Онлайн-кинотеатр | 1 520 | 8 |

**Запланированные покупки**

| Покупка | Сумма | Дата | Источник |
|---|---|---|---|
| Ужин в честь дня рождения | 20 000 ₸ | 2026-11-15 | Свободные |

**История** — генерируется детерминированно (seed по дате) так, чтобы расходы из Free за 30 дней до `today` дали в сумме **360 000 ₸** → `habitDailySpend = 12 000 ₸`. Дни идут парами (i, 29 − i) с суммой 24 000 ₸, отдельный день — от 6 000 до 18 000 ₸ (LCG с seed от даты). День ≥ 12 000 ₸: продукты 50%, кафе 30%, остаток — транспорт/развлечения/прочее по кругу; меньше: продукты 60%, остаток — кафе/транспорт.

**Shared Space «Стамбул»**

| Участник | Вклад |
|---|---|
| Алия (я) | $600 |
| Дана | $520 |
| Арман | $400 |
| Тимур | $320 |
| **Итого** | **$1 840 из $3 200** |

Общие расходы (уже совершённые бронирования):

| Расход | Кто платил | Сумма | Разделение |
|---|---|---|---|
| Апартаменты (депозит) | Алия | $400 | поровну |
| Экскурсия на Босфор | Арман | $160 | поровну |

## 6. Сценарии демо-режима

В Профиль → Демо есть переключатель состояний (нужен для демо и UI-тестов):

| Сценарий | Изменение | Что показывает |
|---|---|---|
| `default` | как в §5 | основной демо |
| `overspent` | Свободные = 20 000, резерв «Аренда и обязательства» = 100 000 | Перерасход: не покрыто 50 000, shortfall 30 000 ₸ |
| `noIncome` | доходов нет | STS до конца месяца + баннер |
| `fresh` | пустой пользователь | Empty states |
| `goalReached` | Подушка = 1 000 000 | Goal Achieved |

## 7. Эталонные расчёты (golden tests)

Все значения проверены отдельной симуляцией. Unit-тесты `OrbitaEngineTests` обязаны воспроизводить их **точно**.

### 7.1 Safe to Spend на 2026-10-28 (`default`)

| Величина | Значение |
|---|---|
| nextIncomeDay | 2026-11-09 |
| periodDays | 12 |
| freeBalance | 180 000 ₸ |
| uncovered (платежи до 9.11 = 150 000, покрыты резервом 150 000) | 0 ₸ |
| planned (ужин 15.11 вне периода) | 0 ₸ |
| **safeToSpend** | **180 000 ₸** |
| **dailyLimit** | **15 000 ₸** |

### 7.2 Перенос ужина на 2026-11-06 (Timeline drag)

| Величина | Значение |
|---|---|
| planned | 20 000 ₸ |
| safeToSpend | **160 000 ₸** (DeltaBadge 180 000 → 160 000) |
| dailyLimit | **13 333 ₸** |

### 7.3 Прогноз (`default`, ужин 15.11, habit 12 000)

| Точка | Free на конец дня |
|---|---|
| 2026-11-08 | 36 000 ₸ |
| 2026-11-09, после распределения зарплаты, до трат | 425 000 ₸ |
| 2026-12-08 | 45 000 ₸ |
| 2027-01-08 | 62 000 ₸ |
| lowestPoint (90 дней) | 36 000 ₸ на 2026-11-08 |
| firstNegativeDay | нет |

Распределение зарплаты 9.11: обязательства +150 000 (баланс был 0), Подушка +60 000, Стамбул +$100 (51 000 ₸), Свободные +389 000.

### 7.4 «Хочу купить MacBook за 600 000 ₸»

| Сценарий | Результат |
|---|---|
| A. Сейчас | `.notPossible`, не хватает **420 000 ₸** |
| B. После зарплаты 9.11 | доступно 425 000 → `.notPossible`, не хватает **175 000 ₸** |
| C. Накопить за 3 мес. | отчисление **200 000 ₸** с зарплаты; freePerCycle 389 000 − 200 000 = **189 000 ₸**; цикл 9.11–9.12 = 30 дней → **6 300 ₸ в день**; привычка 12 000 → вердикт `.tight`; покупка **2027-01-09**; текущий STS не меняется (180 000) |
| C, прогноз при прежней привычке | Free впервые уходит в минус **2026-11-26** (−11 000 ₸). Это показываем как предупреждение на Timeline после создания цели |

### 7.5 Shared Space «Стамбул»: долги

Расходы $560, доля каждого $140. Позиции: Алия +$260, Арман +$20, Дана −$140, Тимур −$140.
Переводы (жадно): **Дана → Алия $140**, **Тимур → Алия $120**, **Тимур → Арман $20**.

### 7.6 Бюджет поездки: Стамбул, 6 дней, Комфорт, 1 человек

| Величина | Значение |
|---|---|
| base | 5 × 3 000 + 6 × (1 800 + 400 + 900) = **33 600 TRY** |
| buffer 10% | 3 360 TRY |
| total | **36 960 TRY** |
| в ₸ | **≈ 443 520 ₸** |
| ±5% | **421 344 – 465 696 ₸** |

### 7.7 Edge cases (`EdgeCaseTests`)

| Ситуация | Ожидание |
|---|---|
| `noIncome` | период до 2026-11-01, 4 дня, STS 180 000, 45 000 в день |
| `overspent` | не покрыто 50 000, STS 0, shortfall 30 000; в прогнозе аренда 1.11 берёт 30 000 из Free, Free на 1.11 = −70 000, первый минус 29.10 |
| today = 2026-11-09 (день зарплаты) | период до 2026-12-09, 30 дней; прогноз не распределяет зарплату повторно |
| Коммуналка из Свободных | не покрыто 15 000, STS 165 000 |
| Резерв 140 000 вместо 150 000 | не покрыто 10 000, STS 170 000 |
| Платёж 12 000 из удалённого Space | STS 168 000 |
| Свободный Space $100 | Free ≈ 231 000, STS 231 000, `isApproximate` |
| Неподтверждённый бонус 300 000 на 30.10 | STS не меняется, период до 9.11 |
| Free на 20.11 (день неподтверждённого фриланса) | 261 000 — фриланс не учтён |

## 8. Открытые вопросы

- Учитывать ли неподтверждённый доход как «оптимистичный сценарий» в Timeline (второй линией)?
- Нужен ли учёт двух зарплат в месяц (аванс и расчёт), типичных для Казахстана? Модель `Schedule` это позволяет, но демо-данные пока с одной.
