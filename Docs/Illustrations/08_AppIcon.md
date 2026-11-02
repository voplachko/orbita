# Иконка приложения (3 варианта)

| Вариант | Файл | Куда положить |
|---|---|---|
| Light (основной) | `AppIcon-Light.png` | `Orbita/Assets.xcassets/AppIcon.appiconset`, слот **Any Appearance** |
| Dark | `AppIcon-Dark.png` | тот же appiconset, слот **Dark** |
| Tinted | `AppIcon-Tinted.png` | тот же appiconset, слот **Tinted** |

Все три — 1024 × 1024 PNG, **без скруглённых углов** (iOS скругляет сама) и без прозрачности у Light.

**Перед генерацией:** приложите утверждённый **OrbitaMark.png** — иконка должна быть его развитием.

## Light — копировать целиком

```
Using the attached brand mark as the exact basis, create an iOS app icon for a fintech app called "Orbita".

Keep the same geometry: a lime circle crossed by one thin tilted orbit. Render it with a very subtle premium depth — a gentle soft inner light on the circle and a faint reflection on the orbit — while staying almost flat and perfectly crisp.

Background: solid deep navy #111F2B filling the whole square.
Mark colour: solar lime #C4F36B.
Composition: square 1024 × 1024 pixels, mark centred, occupying about 58% of the width. Full-bleed square canvas with sharp square corners — do NOT round the corners and do NOT draw a frame, the operating system will mask it.
No text, no letters, no numbers, no extra elements, no drop shadow outside the mark.
```

## Dark — копировать целиком

```
Using the attached brand mark as the exact basis, create the dark-mode variant of an iOS app icon for a fintech app called "Orbita".

Same geometry and placement as the light icon: a lime circle crossed by one thin tilted orbit, centred, about 58% of the width.
Background: pure near-black #0A121A filling the whole square.
Mark colour: solar lime #C4F36B with a slightly stronger soft glow so it reads well on black.
Square 1024 × 1024 pixels, sharp square corners, no frame, no rounded corners.
No text, no letters, no numbers, no extra elements.
```

## Tinted — копировать целиком

```
Using the attached brand mark as the exact basis, create the tinted variant of an iOS app icon.

Same geometry and placement: a circle crossed by one thin tilted orbit, centred, about 58% of the width.
Render the mark in pure grayscale: the circle in light gray #E6E6E6, the orbit in white #FFFFFF.
Background: pure black #000000 filling the whole square.
Square 1024 × 1024 pixels, sharp square corners, no frame, no rounded corners.
No colour at all, no text, no letters, no numbers, no extra elements.
```

## Проверка

- [ ] Углы квадратные (не скруглённые).
- [ ] Знак по центру, одинаковый размер во всех трёх вариантах.
- [ ] Tinted — строго чёрно-белый.
