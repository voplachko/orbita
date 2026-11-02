# Orbita — документация проекта

Источник истины для продукта, дизайна и кода. Coding agent работает **только** по этим документам. Если что-то противоречит коду, прав документ, пока его явно не изменили.

> Orbita — рабочее название. Товарные знаки, домены и App Store ещё не проверены.

## Состав

| Файл | О чём | Когда читать |
|---|---|---|
| [01_PRODUCT_VISION.md](01_PRODUCT_VISION.md) | Концепция, аудитория, позиционирование, гипотезы | Перед любым продуктовым решением |
| [02_FEATURE_SPEC.md](02_FEATURE_SPEC.md) | Фичи, их связи, сквозные сценарии, edge cases | Перед началом работы над фичей |
| [03_DESIGN_SYSTEM.md](03_DESIGN_SYSTEM.md) | Токены, типографика, компоненты, анимации, доступность | Перед любым UI |
| [04_SCREEN_MAP.md](04_SCREEN_MAP.md) | Навигация, экраны, переходы, состояния | Перед созданием экрана |
| [05_MOCK_ENGINE.md](05_MOCK_ENGINE.md) | Модель данных, формулы, демо-данные, эталонные расчёты | Перед любой логикой с деньгами |
| [06_ASSET_GUIDELINES.md](06_ASSET_GUIDELINES.md) | Иллюстрации, брифы, промпты, экспорт | Перед генерацией и подключением графики |
| [Illustrations/](Illustrations/README.md) | **Готовые промпты для ChatGPT** — по файлу на картинку | Когда генерируете иллюстрации и иконку |
| [07_AI_CODING_RULES.md](07_AI_CODING_RULES.md) | Архитектура, SwiftUI-правила, тесты, definition of done | Всегда, до первой строки кода |
| [08_LAUNCH_AND_SPLASH.md](08_LAUNCH_AND_SPLASH.md) | Launch screen, анимированный сплэш, вибрация: исследование и реализация | Перед изменением запуска приложения |
| [Features/](Features/) | Спецификация каждой фичи с acceptance criteria | Во время реализации фичи |

## Фичи MVP

| ID | Фича | Файл |
|---|---|---|
| F01 | Money Spaces | [Features/F01_MONEY_SPACES.md](Features/F01_MONEY_SPACES.md) |
| F02 | Safe to Spend | [Features/F02_SAFE_TO_SPEND.md](Features/F02_SAFE_TO_SPEND.md) |
| F03 | Can I Afford It (сценарий «Хочу купить») | [Features/F03_CAN_I_AFFORD_IT.md](Features/F03_CAN_I_AFFORD_IT.md) |
| F04 | Money Timeline | [Features/F04_MONEY_TIMELINE.md](Features/F04_MONEY_TIMELINE.md) |
| F05 | Shared Spaces | [Features/F05_SHARED_SPACES.md](Features/F05_SHARED_SPACES.md) |
| F06 | Borderless Planner | [Features/F06_BORDERLESS_PLANNER.md](Features/F06_BORDERLESS_PLANNER.md) |

## Как давать задачи coding agent

Одна задача — одна фича или один слой. Шаблон:

```
Прочитай Docs/07_AI_CODING_RULES.md, Docs/03_DESIGN_SYSTEM.md,
Docs/05_MOCK_ENGINE.md и Docs/Features/F02_SAFE_TO_SPEND.md.
Реализуй F02 целиком. Готово, когда выполнены все acceptance criteria
и проходят эталонные тесты из 05_MOCK_ENGINE.md §7.
```

Порядок реализации описан в [07_AI_CODING_RULES.md §9](07_AI_CODING_RULES.md).

## Правило изменений

Документ правится раньше кода. Если в ходе работы решение поменялось, сначала обновить документ, потом код. Каждый документ заканчивается разделом «Открытые вопросы», туда записывать всё, что ещё не решено.
