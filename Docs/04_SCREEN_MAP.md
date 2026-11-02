# 04 · Screen Map

## 1. Навигация верхнего уровня

`TabView`, 4 вкладки + плавающее центральное действие отсутствует (одно главное действие живёт на Home).

| Вкладка | SF Symbol | Корневой экран |
|---|---|---|
| Главная | `house` | `HomeView` |
| Spaces | `square.stack.3d.up` | `SpacesListView` |
| Timeline | `calendar.day.timeline.left` | `TimelineView` |
| Профиль | `person.crop.circle` | `ProfileView` |

Каждая вкладка — свой `NavigationStack` с типизированным `path` (см. 07, §4). Модальные потоки — `.sheet` с `presentationDetents` или `.fullScreenCover` для многошаговых сценариев.

## 2. Карта экранов

```
Launch screen (LaunchScreen.storyboard: LaunchBackground #0F212F + LaunchMark 160 pt)
 └─ SplashView — орбита → вдох → раскрытие с вибрацией (~1,2 с, см. 08)
 └─ Onboarding (вместо приложения, только первый запуск; повторить — Профиль)
     ├─ OB1 «Деньги по назначению»       [OrbitWelcome]
     ├─ OB2 «Сколько можно потратить»     [OrbitConnected]
     ├─ OB3 «Вместе и в любой валюте»     [OrbitFreedom]
     └─ OB4 Выбор старта: «Демо-данные» | «Начать с нуля»
         └─ (с нуля) Setup: домашняя валюта → доход → 3 первых Space

Tab: Главная — HomeView
 ├─ SafeToSpendDetailView (sheet .large)         F02
 ├─ CanIAffordIt flow (fullScreenCover)           F03
 │   ├─ AffordInputView (сумма, название, валюта)
 │   ├─ AffordResultView (3 сценария)
 │   └─ → CreateSpaceFlow (предзаполнено) | → Timeline
 ├─ SpaceDetailView (push)                        F01
 └─ BorderlessPlanner flow (fullScreenCover)      F06

Tab: Spaces — SpacesListView
 ├─ SpaceDetailView (push)
 │   ├─ MoveMoneySheet (sheet .medium)
 │   ├─ EditSpaceView (sheet)
 │   └─ SharedSpaceDetailView (push, если Space общий)  F05
 │       ├─ AddExpenseSheet
 │       ├─ AddContributionSheet
 │       └─ SettlementView (кто кому должен)
 ├─ CreateSpaceFlow (sheet .large)
 │   ├─ тип → имя и иконка → валюта → цель (опц.) → правило пополнения
 │   └─ (тип «Поездка») → BorderlessPlanner
 └─ IncomeRulesView (push)  распределение дохода

Tab: Timeline — TimelineView                       F04
 ├─ EventDetailSheet (sheet .medium)
 └─ AddEventSheet

Tab: Профиль — ProfileView
 ├─ Доходы, домашняя валюта, курсы (демо)
 ├─ Внешний вид (системная / светлая / тёмная)
 ├─ Демо: сбросить данные, сдвинуть «сегодня»
 └─ О проекте
```

## 3. Экраны: содержание и состояния

### HomeView
Сверху вниз:
1. Приветствие + дата (Secondary).
2. **HeroBalanceCard**: «Можно потратить», `180 000 ₸`, «≈ 15 000 ₸ в день · до 9 ноября». Тап → SafeToSpendDetail.
3. Строка быстрых действий: «Хочу купить», «Перевести», «Поездка».
3a. Карточка «Как читать Orbita» (3 подсказки) — после онбординга, пока не нажато «Понятно».
4. «Ближайшее» — 3 события Timeline (горизонтальный скролл) → «Все» ведёт на вкладку Timeline.
5. «Spaces» — сетка 2×N `SpaceCard.compact`, первые 4 + «Все».
6. Мини-график прогноза свободного остатка на 30 дней.

| Состояние | Вид |
|---|---|
| Normal | как выше |
| Overspent | HeroBalanceCard `.overspent`: «0 ₸», под ним «Не хватает 23 000 ₸ на обязательства», CTA «Перераспределить» |
| No income | Hero со STS до конца месяца + InlineBanner «Добавьте доход» |
| Empty (с нуля, нет денег) | EmptyStateView [EmptySpaces] «Создайте первый Space» |

### SafeToSpendDetailView
Раскрытый расчёт как чек (BreakdownRow):
```
Свободные деньги                      180 000 ₸
− Платежи до 9 ноября, не покрытые резервом  0 ₸
− Запланированные покупки                    0 ₸
─────────────────────────────────────────────
Можно потратить                       180 000 ₸
12 дней → 15 000 ₸ в день
```
Ниже — «Что зарезервировано и почему» (список Spaces-резервов с суммами, не входящими в STS).

### AffordResultView
Заголовок: «MacBook · 600 000 ₸». Три `ScenarioCard`:
- **Сейчас** — `.notPossible`: «Не хватает 420 000 ₸».
- **После зарплаты 9 ноября** — `.notPossible`: «Не хватает 175 000 ₸».
- **Накопить за 3 месяца** — `.possible`: «200 000 ₸ с каждой зарплаты · лимит 6 300 ₸ в день вместо привычных 12 000».

Переключатель срока накопления: 2 / 3 / 4 / 6 мес. Primary CTA «Создать цель MacBook». Ghost: «Запланировать на дату».

### TimelineView
Горизонтальная ось дней (90 дней, по умолчанию видны 14) + график прогноза свободного остатка над ней + список событий под ней, сгруппированный по дням. Зона ниже `buffer` подсвечена `criticalBackground`.

### SharedSpaceDetailView
Прогресс к цели (кольцо 120), участники с вкладами (бар-строки), лента расходов, блок «Итог»: «Дана должна Алие 12 500 ₸».

### BorderlessPlanner
Шаги: страна и город → даты → стиль поездки (эконом / комфорт / премиум) → результат: бюджет по категориям в местной валюте и в ₸, «сколько обменять», чувствительность ±5% → «Создать Travel Space».

## 4. Переходы

| Откуда → куда | Тип | Анимация |
|---|---|---|
| Hero → SafeToSpendDetail | sheet | `matchedTransitionSource` + `.navigationTransition(.zoom)` от карточки |
| SpaceCard → SpaceDetail | push | `.zoom` от карточки |
| Создание цели в F03 → Spaces | dismiss + переключение вкладки + подсветка нового Space | `motion.emphasis`, DeltaBadge на Hero |
| Любое изменение денег | in place | `numericText`, DeltaBadge 2,5 с |

При Reduce Motion — стандартные push и sheet без zoom.

## 5. Deep links (для демо и тестов)

`orbita://home`, `orbita://sts`, `orbita://afford?amount=600000&title=MacBook`, `orbita://planner`, `orbita://spaces`, `orbita://space/<id>`, `orbita://timeline`, `orbita://profile`. Реализация — `App/DeepLink.swift`. Нужны, чтобы быстро открывать нужный экран в UI-тестах и на демо.

## 6. Открытые вопросы

- Нужна ли отдельная вкладка «Shared» или общие Spaces достаточно видны внутри Spaces?
- Профиль как вкладка или как аватар в навбаре Home (освободит место под Shared)?
