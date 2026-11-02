# 06 · Asset Guidelines

Семейство иллюстраций Orbita: абстрактные орбитальные объекты — сферы, кольца, матовое стекло, шлифованный металл, мягкое свечение. Никаких 3D-монеток, людей с огромными головами и крипто-символов.

## 1. Главные правила

1. **AI генерирует только арт.** Заголовки, кнопки, пагинация и любой текст рисуются в SwiftUI. Иллюстрация никогда не содержит текста, цифр и UI.
2. **Сначала эталон.** Генерируем и утверждаем одну эталонную иллюстрацию (`OrbitWelcome`). Все остальные генерируются с ней как визуальным референсом, иначе стиль «поплывёт».
3. **Один бриф на ассет.** Ассет без брифа (§4) в проект не попадает.
4. **Фон совпадает с токеном.** Фон иллюстрации — ровно `#111F2B`. Иллюстрации генерируются **только в тёмном варианте** и в интерфейсе всегда лежат на тёмной сцене (`OrbitStage`), так одна картинка работает в обеих темах.
5. **Готовые промпты** для каждой картинки — в [Illustrations/](Illustrations/README.md). Пока картинки нет, `OrbitIllustration` рисует временную орбиту кодом.

## 2. Структура в проекте

```
Orbita/Assets.xcassets/
├── Colors/                      ← цвета из 03_DESIGN_SYSTEM (Any/Dark)
├── Onboarding/
│   ├── OrbitWelcome.imageset/
│   ├── OrbitConnected.imageset/
│   └── OrbitFreedom.imageset/
├── States/
│   ├── EmptySpaces.imageset/
│   ├── GoalCompleted.imageset/
│   └── TransferSuccess.imageset/
└── Brand/
    └── OrbitaMark.imageset/
```

Каждый imageset — Single Scale, один слот Any. Пустые image set'ы уже созданы: перетащите PNG в слот, имена не меняйте.

## 3. Форматы и экспорт

| Тип | Пропорции | Генерация | Финальный экспорт | Формат |
|---|---|---|---|---|
| Onboarding | 3:4 (генерация 2:3, кадрирование) | 1024 × 1536 | 1200 × 1600 | PNG → HEIC в каталоге |
| State | 1:1 | 1024 × 1024 | 960 × 960 | PNG |
| Brand mark | 1:1 | 1024 × 1024 | векторизация → PDF / SVG, Preserve Vector Data | PDF |

- Это размеры исходного растра, а не SwiftUI View. В коде: `Image(...).resizable().scaledToFit()` во фрейме по сетке.
- Объект — в центральных 65% холста, чтобы кадрирование под разные iPhone ничего не отрезало.
- Перед экспортом: убрать шум и артефакты по краям, проверить, что фон ровно равен токену (пипеткой), сжать (`pngquant` / `oxipng`).
- Одна картинка в 1x (single scale): Xcode масштабирует сам, растр достаточно крупный.
- Целевой вес: ≤ 400 КБ на onboarding-ассет, ≤ 150 КБ на state-ассет.

## 4. Шаблон брифа ассета

```
Имя:            OrbitWelcome
Назначение:     Onboarding, экран 1 «Деньги по назначению»
Тема:           dark (фон #111F2B)
Пропорции:      3:4, генерация 1024×1536
Смысл:          одна центральная сфера и две орбиты — деньги в движении, ясность
Ключевые цвета: navy #111F2B, lime #C4F36B (свечение, акцент), blue #648EB5
Референс:       — (это эталон)
Промпт:         см. §5
Статус:         draft | approved
```

## 5. Мастер-промпт (эталон OrbitWelcome)

```
Create an original premium fintech brand illustration for an iOS digital wallet app called "Orbita".

Brand visual direction
Calm Precision — a futuristic yet warm and sophisticated financial brand.

Scene
A beautiful abstract central glass sphere surrounded by two delicate orbital rings, suggesting money in motion, connection, freedom and financial clarity.

Materials
Frosted translucent glass, subtly brushed titanium, delicate matte surfaces, realistic refraction, extremely soft reflections and nuanced ambient lighting.

Color palette
- Deep navy #111F2B
- Solar lime #C4F36B
- Soft blue #648EB5
- Muted lavender #A99BE2

Art direction
High-end editorial 3D artwork, minimal, sculptural, elegant, carefully balanced. Sophisticated fintech brand aesthetic, strong negative space, beautiful light and shadow, no unnecessary details.

Composition
Portrait 2:3 aspect ratio, target 1024 × 1536 pixels.
Place the primary object in the central 65% of the canvas. Keep ample negative space around the object so the artwork can be cropped for different iPhone screen sizes.

Background
Solid deep navy #111F2B, clean and consistent. No grain, no decorative patterns.

Restrictions
No text, no letters, no numbers, no currency symbols, no logos, no UI, no smartphone mockups, no people, no watermarks, no generic cryptocurrency coins.

Output
A clean, polished, production-ready illustration suitable for the upper half of an iOS onboarding screen. No visible frame or border.
```

## 6. Промпты остальных ассетов

Каждый промпт начинается со строки **«Match the exact style, materials, lighting and palette of the attached reference illustration.»** и прикладывается утверждённый `OrbitWelcome`. Блоки *Materials, Color palette, Art direction, Background, Restrictions, Output* копируются из мастер-промпта без изменений. Меняются только *Scene* и *Composition*:

| Ассет | Scene | Composition |
|---|---|---|
| OrbitConnected | Three glass spheres of different sizes connected by thin luminous orbital paths, gently balanced, suggesting money distributed with purpose | Portrait 2:3, 1024×1536, central 65% |
| OrbitFreedom | Several interlocking orbital rings in motion around a small bright lime core, a soft trail of light, suggesting borders dissolving and money travelling | Portrait 2:3, 1024×1536, central 65% |
| EmptySpaces | A single empty, softly glowing orbital ring with nothing inside it, calm and inviting, a sense of potential | Square 1:1, 1024×1024, central 60% |
| GoalCompleted | A closed, fully lit orbital ring with a glowing lime sphere at its centre, subtle radiant light, a sense of completion | Square 1:1, 1024×1024, central 60% |
| TransferSuccess | A tiny glass sphere passing along one orbital arc, minimal, quick, light | Square 1:1, 1024×1024, central 50% |
| OrbitaMark | Simple geometric emblem: a solid sphere and one tilted orbit, flat, two colours only (#111F2B and #C4F36B), suitable for vectorisation, no gradients | Square 1:1, centred, 70% |

Светлые варианты (Any): заменить в *Background* цвет на `#F7F8F5` и добавить «Slightly deeper shadows to keep the glass readable on a light background».

## 7. Использование в UI

| Экран | Ассет | Размер в UI |
|---|---|---|
| Onboarding 1–3 | OrbitWelcome / Connected / Freedom | верхние ~52% экрана, `scaledToFit`, по центру |
| Empty Spaces, пустой Timeline | EmptySpaces | 160 × 160 pt |
| Цель достигнута | GoalCompleted | 200 × 200 pt + haptic success |
| Успешный перевод между Spaces | TransferSuccess | 96 × 96 pt |
| Иконка приложения, about | OrbitaMark | — |

- Иллюстрации декоративны: `.accessibilityHidden(true)`. Смысл всегда передаёт текст рядом.
- При Reduce Motion — без параллакса и «парения». В обычном режиме допустимо медленное вертикальное «дыхание» ±4 pt, период 6 с.

## 8. Иконка приложения

Строится из OrbitaMark: лаймовая сфера и орбита на Ink-фоне. Нужны варианты Light, Dark и Tinted (iOS 18+). Источник — один 1024×1024 PNG без прозрачности на каждый вариант.

## 9. Открытые вопросы

- ~~Нужны ли светлые версии?~~ Решено: нет, все иллюстрации на тёмной сцене.
- Генерировать в ChatGPT Image Generation или в другом инструменте, где есть style reference и seed?
