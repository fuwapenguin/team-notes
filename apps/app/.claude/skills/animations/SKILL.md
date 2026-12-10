---
name: animations
description: Motion conventions for Team Notes — motion tokens (durations, curves), the mandatory reduced-motion settled state, shared animation primitives (entrances, cross-fade, press effect, loading indicator), skeleton-loader style, route transitions, performance rules and how to test motion. Use when adding or changing any animation, transition, entrance, shimmer, skeleton or microinteraction.
---

# Motion & animation

New motion reuses the project's motion tokens and shared primitives. Do not invent parallel timing,
curves or entrance widgets. Names below use the `App` prefix; read them as `Tn*`.

## The house feeling

Motion expresses the brand, so the project decides its character once and writes it down in its
docs (for example "calm, premium, unhurried" or "quick and energetic"). Then:

- Pacing follows that decision consistently; a deliberately slow transition is fine if it is the
  house style.
- **No overshoot or bounce on everyday UI.** An elastic or back-out curve is reserved for rare,
  deliberate accents. Default to the standard ease-out curve.
- **Animate transform and opacity only, never layout.** Animating `height`, `width` or `padding`
  causes jank and, on web, expensive `saveLayer` passes.
- Every animation has a **reduced-motion settled state**. Non-negotiable.

## Motion tokens — never hardcode timing

All UI-motion `Duration` and `Curve` values come from `lib/presentation/styling/motion_styles.dart`.
A raw `Duration(milliseconds: …)` or `Curves.*` in animation code is a review finding.

Starter set (the project's file is the source of truth):

| `MotionDurations` | ms | Use |
|---|---:|---|
| `micro` | 100 | press feedback, tiny state flips |
| `quick` | 200 | small component transitions |
| `standard` | 300 | default entrance / cross-fade |
| `slow` | 400 | larger surfaces |
| `slower` | 500 | sheets, big reveals |
| `calmGlide` | 800 | shell / tab cross-fade, if the house style is calm |
| `shimmer` | 1500 | one skeleton sweep |
| `stagger` | 50 | delay between staggered items |
| `pulseLoop` | 1200 | loop period for a short repeating cue |
| `orbit` | 2000 | loop period for one full rotation |
| `idleDrift` | 2800 | loop period for slow ambient drift |

Use `shimmer` for a sweep, never for a rotation; loop periods are for perpetual motion only.

| `MotionCurves` | Curve |
|---|---|
| `standard` | `Curves.easeOutCubic` |
| `inOut` | `Curves.easeInOutCubic` |
| `accelerate` | `Curves.easeInCubic` |
| `emphasized` | `Curves.easeOutBack` (accents only) |
| `bounce` | `Curves.elasticOut` (rare, deliberate) |

**Tokens are for animation only.** Do not tokenise `Timer`, debounce, cooldown, `Future.delayed` or
date-math durations — those are not motion.

## Reduced motion — always

A `useReducedMotion()` hook (or a helper) wraps `MediaQuery.disableAnimationsOf(context)`. Every
animating widget reads it and renders its **settled end state** when true: opacity 1, scale 1, no
repeat, `Duration.zero` switches.

```dart
final reduceMotion = useReducedMotion();
final controller = useAnimationController(
  duration: reduceMotion ? Duration.zero : MotionDurations.slow,
);
useEffect(() {
  if (reduceMotion) return null;   // settled: never start the loop
  controller.repeat();
  return null;
}, [reduceMotion]);
```

For a looping effect that needs a per-frame `ShaderMask` or similar, the reduced-motion path removes
the effect entirely rather than freezing it: that is both the settled state and the removal of the
per-frame cost.

## Shared primitives — reach for these, do not reinvent

Keep them in `lib/presentation/widgets/animation/`, token-based and reduced-motion-aware. Typical
set:

- **`AppStaggeredEntrance`** — index-based staggered reveal for list or section items (`index`,
  `child`; tunable `beginOffset`, `beginScale`, `staggerDelay`, `duration`). First-load reveal for
  the `data:` state. **Stagger the first screenful only**, never the whole list.
- **`AppBlockEntrance`** — a single fade + scale-in block.
- **`AppCrossFade`** — swap between states with a fade and a small slide. Use instead of a bare
  `AnimatedSwitcher` for content swaps.
- **`AppPressEffect`** — press-scale feedback (about 1.0 → 0.97) via a raw `Listener` that never
  steals the tap. Bake it into the button and chip; wrap other tappables with it.
- **Shell branch container** — the tab / branch cross-fade of the navigation shell.
- **The house loading indicator** — the project's one loading animation, wrapped by
  `LoadingOverlay`, sized from tokens, caption passed in already localized.

If a new need is close to an existing primitive, add a parameter; do not fork it.

## Skeleton loaders

Long or paginated lists show a **layout-matched shimmer skeleton** in `loading:`, never a bare
spinner (see `resilient-list-loading`). House style:

- A moving `LinearGradient` sweep driven by a controller with `MotionDurations.shimmer`; `begin` /
  `end` `Alignment` shifted by `controller.value`.
- Colors from theme alpha, never hardcoded greys: base `context.color.onSurface.withAlpha(15)`,
  highlight `withAlpha(30)`, solid placeholder blocks `withAlpha(25)` (tune per project).
- Radii from `RadiusStyles`, spacing from `SpacingStyles`; rows shaped like the real rows.
- Staggered start per row.
- **The reduced-motion guard**: render static blocks and never call `repeat()`.

Hand-rolling the skeleton is usually less code than a skeleton package; adding one is a
new-dependency decision.

## Route transitions

Use one shared helper for page transitions on GoRouter's `CustomTransitionPage` (for example
`appFadeThroughPage` / `appSharedAxisPage`): fade-through for detail pushes, shared axis for
sibling steps, `Hero` for a shared element (avatar → detail). The first-party `animations` package
(publisher flutter.dev) provides `FadeThroughTransition`, `SharedAxisTransition` and
`PageTransitionSwitcher`, the reference Material motion implementations; prefer it over hand-rolling
those transitions. Add the dependency in the same change as the helper, the route wiring and the
tests — never a bare dependency with no consumer.

## Where animation state lives

Only in widgets: hooks (`HookWidget` / `HookConsumerWidget` with `useAnimationController`) or a
`State` with a `TickerProvider`, whichever the project uses. Never in controllers, notifiers or
services.

## Testing motion

- Drive frames with `tester.pump(duration)`. **Never `pumpAndSettle` with a repeating or looping
  animation on screen** — it never settles and the test hangs.
- Every animated widget has one test that sets reduced motion (`MediaQuery(data:
  MediaQueryData(disableAnimations: true), …)`) and asserts the settled render.

## Definition of done for any motion change

- [ ] Tokens only — no raw durations or curves
- [ ] Reduced-motion path renders settled, with a test
- [ ] Transform / opacity only; no idle `saveLayer` on web
- [ ] Animation state lives in the widget
- [ ] Tests use `pump(duration)`; no `pumpAndSettle` on loops
- [ ] Reuses or extends a shared primitive

## Hard don'ts

Scanline / CRT / HUD chrome, heavy parallax, scroll-jacking, cinematic intros, bouncy springs on
everyday UI, full-list stagger, confetti on routine actions, and ambient motion the user consciously
notices. Character or ambient "alive" motion (glows, mascots, Rive scenes) needs an explicit product
decision first.

## Related skills

- `styling-theming` — the token files these sit next to
- `ui-components` — widgets with built-in press feedback and loading
- `resilient-list-loading` — when a skeleton is required
- `go-router-navigation` — where page transitions are wired
