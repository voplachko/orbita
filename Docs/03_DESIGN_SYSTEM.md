# 03 · Design System — Calm Precision

Спокойные поверхности, очень ясная финансовая информация, один узнаваемый акцент, выразительная типографика. Не копируем ни Kaspi, ни Revolut. Никаких «кислотных свечек» криптобирж.

## 1. Цвета

### 1.1 Базовая палитра (бренд)

| Токен | HEX | Роль |
|---|---|---|
| `orbitInk` | `#111F2B` | Основной тёмный: текст в светлой теме, фон в тёмной |
| `solarLime` | `#C4F36B` | Единственный акцент: фон primary-кнопки, активное состояние, прогресс цели |
| `cloud` | `#F7F8F5` | Фон приложения в светлой теме |
| `pureWhite` | `#FFFFFF` | Карточки в светлой теме |
| `mutedSlate` | `#788791` | Декоративные линии, иконки второго плана, тёмная тема: вторичный текст |
| `orbitBlue` | `#648EB5` | Графики, ссылки в тёмной теме |
| `softViolet` | `#A99BE2` | Графики, Shared Spaces, иллюстрации. **Только декор** в светлой теме |
| `positive` | `#258463` | Приход, успех |
| `critical` | `#D65E61` | Перерасход, ошибка (фон и иконки) |

### 1.2 Проверка контраста (WCAG 2.x)

Посчитано по формуле относительной яркости. AA: ≥ 4.5 для обычного текста, ≥ 3.0 для крупного текста (≥ 18 pt или ≥ 14 pt bold) и элементов интерфейса.

| Пара | Контраст | Вердикт |
|---|---|---|
| Ink на White | 16.74 | ✅ любой текст |
| Ink на Cloud | 15.70 | ✅ любой текст |
| Ink на Lime | 13.05 | ✅ текст на primary-кнопке |
| **Lime на White** | **1.28** | ❌ **никогда**: ни текст, ни иконки, ни тонкие линии |
| Lime на Ink | 13.05 | ✅ акцент в тёмной теме |
| **Slate на White** | **3.70** | ⚠️ только крупный текст и иконки → для текста `textSecondary` |
| **Slate на Cloud** | **3.47** | ⚠️ то же |
| **Blue на White** | **3.45** | ⚠️ только графики → для ссылок `link` |
| **Violet на White** | **2.48** | ❌ только декор |
| Positive на White | 4.61 | ✅ на грани, только Medium и жирнее |
| **Critical на White** | **3.73** | ⚠️ для текста `criticalText` |
| Slate на Ink | 4.52 | ✅ на грани |
| **Positive на Ink** | **3.63** | ⚠️ в тёмной теме `positive` = `#4FBF8F` |
| Critical на Ink | 4.49 | ⚠️ в тёмной теме `critical` = `#F08A8C` |

**Производные текстовые оттенки** (добавлены по результатам проверки):

| Токен | HEX | Контраст | Где |
|---|---|---|---|
| `slateText` | `#5F6E78` | 5.27 на White / 4.94 на Cloud | вторичный текст, светлая тема |
| `slateTextDark` | `#9AA7B0` | 6.80 на Ink / 5.88 на InkRaised | вторичный текст, тёмная тема |
| `blueText` | `#3F6B93` | 5.62 на White | ссылки, светлая тема |
| `criticalText` | `#B8474A` | 5.20 на White | текст ошибок, светлая тема |
| `positiveDark` | `#4FBF8F` | 7.32 на Ink | positive в тёмной теме |
| `criticalDark` | `#F08A8C` | 6.95 на Ink | critical в тёмной теме |
| `inkRaised` | `#1B2B39` | — | карточки в тёмной теме |

### 1.3 Семантические токены (используются в коде)

Код **никогда** не обращается к базовой палитре напрямую. Только семантика:

| Семантический токен | Light | Dark |
|---|---|---|
| `background` | cloud `#F7F8F5` | orbitInk `#111F2B` |
| `surface` | pureWhite `#FFFFFF` | inkRaised `#1B2B39` |
| `surfaceSecondary` | `#EEF0EB` | `#233545` |
| `textPrimary` | orbitInk | cloud |
| `textSecondary` | slateText `#5F6E78` | slateTextDark `#9AA7B0` |
| `textOnAccent` | orbitInk | orbitInk |
| `accent` | solarLime | solarLime |
| `accentSubtle` (фон бейджа) | `#C4F36B` @ 24% | `#C4F36B` @ 16% |
| `separator` | orbitInk @ 8% | cloud @ 10% |
| `link` | blueText `#3F6B93` | orbitBlue `#648EB5` |
| `positive` | positive `#258463` | positiveDark `#4FBF8F` |
| `critical` | criticalText `#B8474A` | criticalDark `#F08A8C` |
| `criticalBackground` | `#D65E61` @ 12% | `#D65E61` @ 20% |
| `chart1…chart4` | Ink, Blue, Violet, Lime-on-dark only | Lime, Blue, Violet, Slate |

Цвета задаются **в коде**: `DesignSystem/Tokens/OrbitColors.swift`, динамические `UIColor` с вариантами Light/Dark. В каталоге ассетов их нет: Xcode генерирует Swift-символы для colorset'ов, и они конфликтовали бы с токенами. В коде токены называются с префиксом: `.orbitBackground`, `.orbitTextPrimary`, `.orbitAccent` и т. д. (`extension ShapeStyle where Self == Color`). Сырая палитра — `OrbitPalette`, во views не используется.

**Правило акцента:** на экране не больше **одного** лаймового элемента-действия. Лайм означает «главное действие» или «главную цифру», а не украшение.

**Тёмная сцена (`OrbitStage`)** — фирменный приём: поверхность `orbitInk` в обеих темах, текст `cloud`, акцент `solarLime`. На ней лежат Hero Balance Card и **все иллюстрации**. Поэтому иллюстрации генерируются только в тёмном варианте и подходят для обеих тем.

## 2. Типографика

Системное семейство SF Pro. Все суммы — **tabular (monospaced) digits**: `.monospacedDigit()`.

| Роль | Стиль | Базовый размер | SwiftUI text style (масштабирование) |
|---|---|---|---|
| Hero Balance | SF Pro Rounded, Semibold | 38 pt | `.largeTitle` → `.system(size: 38, weight: .semibold, design: .rounded)` с `relativeTo: .largeTitle` |
| Screen Title | SF Pro Display, Bold | 30 pt | `relativeTo: .title` |
| Section Title | SF Pro, Semibold | 21 pt | `relativeTo: .title3` |
| Body | SF Pro, Regular | 16 pt | `relativeTo: .body` |
| Secondary | SF Pro, Regular | 14 pt | `relativeTo: .subheadline` |
| Caption | SF Pro, Medium | 12 pt | `relativeTo: .caption` |
| Button | SF Pro, Semibold | 16 pt | `relativeTo: .body` |

Фиксированные размеры — это база композиции, а не запрет на Dynamic Type. В коде: `.orbitFont(.hero)` / `.orbitFont(.body, weight: .semibold)` — модификатор с `@ScaledMetric(relativeTo:)`, все стили масштабируются. Hero Balance при accessibility-размерах переносится, а не обрезается (`minimumScaleFactor(0.6)` + `lineLimit(1)`, на AX-размерах до 2 строк).

**Формат денег:**
- ₸: `450 000 ₸` — пробел-разделитель тысяч (неразрывный, U+202F), символ после числа.
- $ / €: `$12,840.50` в en-локали, `12 840,50 $` в ru-локали. Используем `Decimal.FormatStyle.Currency` с локалью пользователя, без ручного форматирования.
- Копейки и тиыны: в ₸ не показываем (округление вниз до тенге в UI, точно — в расчётах). В $/€ показываем всегда.
- Приблизительные суммы: префикс `≈`.
- Отрицательные: `−12 000 ₸` (минус U+2212, а не дефис).

## 3. Пространство и геометрия

| Токен | Значение |
|---|---|
| `space.xxs` | 4 |
| `space.xs` | 8 |
| `space.s` | 12 |
| `space.m` | 16 |
| `space.l` | 24 |
| `space.xl` | 32 |
| `space.xxl` | 48 |
| `screenPadding` | 20 |
| `radius.field` | 12 |
| `radius.card` | 20 |
| `radius.container` | 28 |
| `buttonHeight` | 56 |
| `minTapTarget` | 44 × 44 |

Все углы — `.continuous` (squircle).

## 4. Тени и материалы

- Светлая тема: карточки без рамки, тень `y: 8, blur: 24, Ink @ 6%`. Отключается при Increase Contrast, вместо неё рамка `separator`.
- Тёмная тема: без теней, разделение через `surface`/`background`.
- `.ultraThinMaterial` только для плавающих элементов (tab bar, sticky header). Не для карточек с деньгами: суммы всегда на непрозрачном фоне.

## 5. Компоненты

Каждый компонент живёт в `DesignSystem/Components/`, имеет `#Preview` в светлой и тёмной теме и на AX-размере шрифта.

| Компонент | Описание | Варианты |
|---|---|---|
| `OrbitButton` | 56 pt, `radius.field`, полная ширина | `.primary` (lime / ink text), `.secondary` (surfaceSecondary / textPrimary), `.ghost` (текст `link`), `.destructive` |
| `MoneyText` | Сумма + валюта, tabular digits, анимация смены значения (`.contentTransition(.numericText())`) | `.hero`, `.title`, `.body`, `.caption`; `approximate: Bool`; `signed: Bool` |
| `HeroBalanceCard` | Ink-карточка: метка, MoneyText.hero, подстрока «в день», кнопка раскрытия | `.safeToSpend`, `.overspent` |
| `SpaceCard` | Иконка (SF Symbol), имя, баланс, прогресс к цели | `.compact` (сетка 2×N), `.row` (список) |
| `GoalProgressRing` | Кольцо прогресса, лаймовый трек на ink или ink на cloud | размер 32/56/120 |
| `BreakdownRow` | Строка расчёта «− Аренда 150 000 ₸» с объяснением | `.plus`, `.minus`, `.total` |
| `DeltaBadge` | «180 000 → 142 000 ₸» при изменении плана | `.positive`, `.negative`, `.neutral` |
| `ScenarioCard` | Вариант в Can I Afford It: заголовок, вердикт, 3 метрики | `.recommended`, `.possible`, `.notPossible` |
| `TimelineEventChip` | Событие на шкале, перетаскиваемое | по типу события |
| `MemberAvatarStack` | Аватары участников Shared Space (инициалы на цветном фоне) | до 4 + «+N» |
| `CurrencyPill` | Флаг-эмодзи + код валюты | `.selectable` |
| `EmptyStateView` | Иллюстрация 1:1, заголовок, текст, один CTA | — |
| `InlineBanner` | Предупреждение внутри экрана | `.info`, `.warning`, `.critical` |

## 6. Иконография

Только SF Symbols, в основном `.monochrome` и `.hierarchical`. Не раскрашивать каждый символ в свой цвет.

| Сценарий | SF Symbol |
|---|---|
| Главная | `house` |
| Spaces | `square.stack.3d.up` |
| Timeline | `calendar.day.timeline.left` |
| Перевод | `arrow.up.right` |
| Обмен валют | `arrow.left.arrow.right` |
| Аналитика | `chart.bar.xaxis` |
| Совместные расходы | `person.2` |
| Поездка | `airplane` |
| Хочу купить | `cart.badge.questionmark` |
| Безопасность | `lock.shield` |
| Настройки | `gearshape` |

Иконки Spaces выбирает пользователь из курируемого набора (около 24 символов): `house`, `airplane`, `shield`, `laptopcomputer`, `gift`, `heart`, `car`, `graduationcap`, `pawprint`, `bag`, `fork.knife`, `cross.case`, `sparkles` и т. д.

## 7. Анимации

| Токен | Значение | Где |
|---|---|---|
| `motion.quick` | `.snappy(duration: 0.18)` | нажатия, переключатели |
| `motion.standard` | `.smooth(duration: 0.25)` | смена состояний карточек |
| `motion.emphasis` | `.spring(duration: 0.35, bounce: 0.15)` | раскрытие расчёта, появление DeltaBadge |
| `motion.numeric` | `.contentTransition(.numericText(value:))` | все MoneyText |

**Reduce Motion:** все пружины заменяются на `.opacity` crossfade 0.2 с; никаких масштабов и перемещений. Проверяется через `@Environment(\.accessibilityReduceMotion)` внутри токена, а не в каждом View.

Haptics: `.sensoryFeedback(.success)` при достижении цели, `.selection` при перетаскивании на Timeline, `.warning` при вердикте «невозможно».

## 8. Доступность — обязательный минимум

- Каждая сумма имеет `accessibilityLabel` словами: «Можно потратить сто восемьдесят тысяч тенге, пятнадцать тысяч в день».
- Hero-карточка — один accessibility-элемент с `accessibilityHint` «Дважды коснитесь, чтобы увидеть расчёт».
- Графики (Timeline, прогресс) имеют `accessibilityChartDescriptor` или текстовое описание.
- Перетаскивание на Timeline дублируется действием «Перенести на дату…» (`accessibilityAction`).
- Цвет никогда не единственный носитель смысла: перерасход = красный + иконка + текст.
- Поддержка Dynamic Type до AX5, светлой и тёмной темы, Increase Contrast, Reduce Motion, Reduce Transparency.

## 9. Открытые вопросы

- Нужна ли «фирменная» анимация орбиты на Hero-карточке (медленное вращение кольца) или это шум?
- Тёмная тема по умолчанию для демо (дороже выглядит) или по системе? Сейчас: по системе, переключатель в Профиле.
