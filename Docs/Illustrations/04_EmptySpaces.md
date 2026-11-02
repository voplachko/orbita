# EmptySpaces

| | |
|---|---|
| Где в приложении | Пустые состояния: нет Spaces, пустой Timeline |
| Файл | `EmptySpaces.png` |
| Куда положить | `Orbita/Assets.xcassets/States/EmptySpaces.imageset` (слот **Any**) |
| Пропорции | 1:1 квадрат, генерация 1024 × 1024 |
| Фон | ровно `#111F2B` |

**Перед генерацией:** Приложите к сообщению утверждённый **OrbitWelcome.png** как референс.

## Промпт — копировать целиком

```
Match the exact style, materials, lighting, camera angle, rendering quality and color palette of the attached reference illustration. It must look like part of the same series.

Create an original premium fintech brand illustration for an iOS digital wallet app called "Orbita".

Brand visual direction
Calm Precision — a futuristic yet warm and sophisticated financial brand.

Scene
A single empty orbital ring of frosted glass, softly glowing from within, floating at a gentle tilt. Nothing inside it yet. Calm and inviting — a sense of potential and a place waiting to be filled.

Materials
Frosted translucent glass, subtly brushed titanium, delicate matte surfaces, realistic refraction, extremely soft reflections and nuanced ambient lighting.

Color palette (use only these)
- Deep navy #111F2B (background and shadows)
- Solar lime #C4F36B (the single accent: glow, core, highlights)
- Soft blue #648EB5 (cool reflections)
- Muted lavender #A99BE2 (subtle secondary reflections)

Art direction
High-end editorial 3D artwork, minimal, sculptural, elegant, carefully balanced. Sophisticated fintech brand aesthetic, strong negative space, beautiful light and shadow, no unnecessary details.

Background
Solid deep navy #111F2B, perfectly flat and uniform from edge to edge. No gradient vignette, no grain, no decorative patterns, no floor, no horizon.

Restrictions
No text, no letters, no numbers, no currency symbols, no logos, no UI, no smartphone mockups, no people, no hands, no watermarks, no signatures, no coins, no banknotes, no cryptocurrency symbols, no frame or border.

Composition
Square 1:1 aspect ratio, 1024 × 1024 pixels. Centre the ring and keep it inside the central 60% of the canvas.

Output
A clean, polished, production-ready spot illustration for an empty state in an iOS app.
```

## Проверка перед тем, как класть в проект

- [ ] Нет текста, цифр, символов валют, логотипов.
- [ ] Фон ровный `#111F2B` (проверить пипеткой в углах и по центру краёв).
- [ ] Объект не касается краёв, вокруг много пустого места.
- [ ] Стиль совпадает с OrbitWelcome: материалы, свет, лайм только как акцент.
