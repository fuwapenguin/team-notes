---
name: styling-theming
description: Token-driven styling and theming for Team Notes — context.color / context.textStyle extensions, semantic color extension, spacing, radius, elevation, icon-size and breakpoint tokens, shadow presets, padding ownership, dark mode and contrast rules. Use whenever writing, adjusting or reviewing layout, spacing, colors, typography, shadows or responsive code.
---

# Styling & theming

Every color, text style, spacing, radius, elevation, icon size and breakpoint comes from a project
token or a context extension. A raw number or hex value in a layout is a finding.

Names below use the `App` prefix (`AppTheme`, `AppCard`, `AppColorsScheme`); in this project read
them as `Tn*`. All styling code lives in `lib/presentation/styling/`. Token values are
defined there; [reference.md](reference.md) has the structure and starter values.

## The rule

| Need | Use |
|---|---|
| Colors | `context.color.*` |
| Typography | `context.textStyle.*` |
| Spacing | `SpacingStyles.*` |
| Radius | `RadiusStyles.borderRadius*` (or `radius*` doubles) |
| Elevation | `ElevationStyles.*` |
| Icon sizes | `IconSizeStyles.*` |
| Breakpoints | the project breakpoint helper |
| Shadows | the project shadow helper + presets |

Forbidden outside `lib/presentation/styling/`: `Colors.red`, `Color(0xFF…)`, `Color.fromARGB(…)`,
`TextStyle(fontSize: …)`, `EdgeInsets.all(16)`, `SizedBox(height: 24)`, `BorderRadius.circular(8)`,
`elevation: 3`, `Icon(size: 20)`, `if (width > 600)`, a hand-built `BoxShadow` list.

## Access: `context.color` and `context.textStyle`

```dart
extension AppThemeContext on BuildContext {
  ColorScheme get color => Theme.of(this).colorScheme;
  TextTheme get textStyle => Theme.of(this).textTheme;
  Color get transparent => Colors.transparent;
}
```

So `context.color.primary`, `context.color.error`, `context.textStyle.headlineMedium`: the full
Material 3 `ColorScheme` and `TextTheme`, nothing new to memorise. **`Theme.of(context)` in a screen
or widget is a finding** — it bypasses the extension everything else reads.

## Project colors: an extension on `ColorScheme`

Material's `ColorScheme` has no success, warning or status colors. Add them once, in the styling
layer, keyed on **the scheme's own `brightness`**:

```dart
extension AppColorsScheme on ColorScheme {
  Color get success => brightness == Brightness.light ? _successLight : _successDark;
  Color get warning => brightness == Brightness.light ? _warningLight : _warningDark;
  Color get border => brightness == Brightness.light ? _borderLight : _borderDark;
  // ...
}
```

- **Never read `platformBrightness`** (`SchedulerBinding…platformDispatcher.platformBrightness`,
  `MediaQuery.platformBrightnessOf`) in a color getter. It follows the OS, not the app's theme, so an
  in-app light/dark switch leaves those colors behind.
- **Every token gets a light and a dark value.** The same value in both themes is allowed but must be
  a decision: check contrast on the dark surface.
- **A brand color that is deliberately fixed in both themes** (splash, print accent) gets a name that
  says so, and is never used as a generic dark surface.
- Alternative: a `ThemeExtension<AppSemanticColors>` read with
  `Theme.of(context).extension<AppSemanticColors>()!`, which also interpolates during theme
  animation. Pick one mechanism per project and expose it through `context.color` either way.

Typical semantic set (define what the product needs, no more): `success`, `warning`,
`caution`/`danger` (destructive), `info`, `pending`, `notice` (needs attention), `progress`
(milestone, not done), `inProgress`, `errorMuted` and `pendingMuted` (soft variants for
cancelled / unknown), `border`, `borderSubtle`, `disabled`, `overlay` (scrim behind dialogs and
loading overlays). See [reference.md](reference.md) for the meaning of each.

**Domain status colors** (an order status, a rating band, a badge tier) map an enum to tokens in one
place — an extension in the styling layer — with dark variants. Never pick the color at the call
site.

## Typography — `context.textStyle`

Material 3 scale only: `display*`, `headline*`, `title*`, `body*`, `label*` (Large / Medium /
Small). Font family and weights are set once in the theme's `TextTheme`; never per widget.

```dart
Text(context.loc.total, style: context.textStyle.labelMedium)
Text(
  value,
  style: context.textStyle.headlineLarge?.copyWith(color: context.color.primary),
)
```

Vary one property with `copyWith` from a token. Never `TextStyle(fontSize: 18, fontFamily: …)`.

## Spacing — `SpacingStyles`

An 8dp grid; the 4 token is the only exception (micro gaps).

```dart
const SizedBox(height: SpacingStyles.largeSpacing)
const EdgeInsets.all(SpacingStyles.containerPadding)
```

- **Pick by intent, not by value.** `mediumSpacing` (a section gap) and `containerPadding` (inside a
  card) may both be 16 today; using the right one means changing container padding later does not
  move every section gap.
- If `containerPadding` differs per platform (for example wider on web), it is still the one token
  every container uses. Never hardcode the per-platform values at a call site.
- A scrollable list under a fixed bottom navigation bar needs `bottomNavigationBarSpacing` of bottom
  padding, or the last item sits under the bar.

## Who owns the padding

Two widgets own the standard inset, and nothing adds to it. Breaking this is what makes "the padding
is different on every screen" a real complaint.

1. **The page gutter belongs to the project scaffold** (`AppScaffold`, `bodyPadding` defaulting to
   `containerPadding`). A screen does not wrap its body in another `Padding`, and a list inside it
   does not set its own horizontal padding — either one doubles the gutter. Full-bleed content passes
   `bodyPadding: 0` **and re-applies `containerPadding` to its own content**.
2. **A card's inner padding belongs to the project card** (`AppCard`, default `containerPadding`). A
   card's child does not wrap itself in `Padding`. Full-bleed children (a tappable row whose ripple
   must reach the card edge, a `ListTile`) pass `padding: EdgeInsets.zero` and handle their own.

Use the project card, never a raw `Card`: the project card carries the shared radius, border and
shadow. Note that Material `Card` has a default outer `margin` of 4 on every side; if the project
card inherits it, the gap between two cards is 8 more than the `SizedBox` token says. Know whether
yours does before "fixing" a gap with a smaller token.

## Radius — `RadiusStyles`

Each size ships a `double` (`radiusMedium`) and a ready-made `BorderRadius` (`borderRadiusMedium`).

```dart
borderRadius: RadiusStyles.borderRadiusMedium          // right
borderRadius: BorderRadius.circular(8)                 // wrong
borderRadius: BorderRadius.circular(RadiusStyles.radiusMedium) // wrong: allocates a new one each build
```

The doubles are for the cases that genuinely need one corner or a `Radius.circular`. Never derive a
radius from a spacing token.

## Elevation — `ElevationStyles`

Named steps (`none`, `small`, `medium`, `large`, `extraLarge`). No numeric `elevation:` anywhere.
Reserve elevation for real `Material` widgets; decorated containers use the shadow helper.

## Shadows — one helper, named presets

The project has **one** shadow helper, for example a `.withOutsideShadowStyle(context,
style: AppShadowStyles.card, …)` extension that draws the shadow outside the widget bounds so it
works with transparent backgrounds and rounded corners. It comes with named presets
(`card`, `subtleCard`, `tile`, `navigationRail`, …). Each preset bakes in blur, spread, offset and an
alpha applied to `context.color.shadow`.

- Use a preset. A raw one-off overload is only for a shadow that fits no preset.
- **Never** a hand-built `BoxShadow` list in a `BoxDecoration`.
- The project card already applies its shadow; do not wrap it again.
- If the project has no shadow helper yet, use `ElevationStyles` on a `Material` and create the
  helper when the second custom shadow appears.

## Icon sizes — `IconSizeStyles`

`extraSmallIcon`, `smallIcon`, `mediumIcon` (Material default), `largeIcon`, `extraLargeIcon`. Pair
`smallIcon` with body text and `mediumIcon` with labels. Never `size: 20`.

## Responsive layout

- One breakpoint helper for the project (`BreakpointStyles` constants, or a
  `getScreenWidget(mobile:, tablet:, desktop:)` helper that falls back to the next smaller layout).
  Never a raw `if (width > 600)`.
- Read screen width with `MediaQuery.sizeOf(context)` (rebuilds only on size change), never
  `MediaQuery.of(context).size`. For a widget's own available width use `LayoutBuilder`.
- **Know what your helper keys on.** Some helpers treat every non-web build as "mobile" regardless of
  width (`isMobile => !kIsWeb || compact`), so a native tablet or desktop window never reaches the
  tablet branch. If you need width-based layout where the helper ignores width, you need a different
  helper — say so instead of quietly adding a `MediaQuery` check next to it.
- Cap content width on very wide screens with the `maxContentWidth` token and center it.
- Information-dense screens get a wide layout even when the product is mobile-first.

## Dark mode

- Define both `AppTheme.light` and `AppTheme.dark` with `useMaterial3: true`.
- `themeMode` defaults to `ThemeMode.system`; a user override is persisted.
- App bar, scaffold background and other component themes are configured once in the theme. Do not
  override them per screen; if a screen needs a different background, color a container in its body.

## Contrast and accessibility

- Text and essential icons must meet WCAG AA contrast against their background in both themes:
  4.5:1 for normal text, 3:1 for large text and UI component boundaries. Check every new token pair
  in light and dark.
- Never signal state by color alone; pair it with an icon or text.
- Do not set fixed text heights or clip text: layouts must survive the platform text-scale setting.

## Formatting

- Trailing commas everywhere, so `dart format` wraps readably and diffs stay small.
- Format on save or via the `auto-format-dart` hook if the project has it.

## Common mistakes

1. `Colors.X` or a hex literal in widget code — bypasses dark mode and the tokens.
2. `Theme.of(context).colorScheme.x` / `.textTheme.x` instead of `context.color` / `context.textStyle`.
3. Raw `EdgeInsets` / `SizedBox` numbers; double padding from wrapping a scaffold body or card child.
4. `BorderRadius.circular(n)` when a `borderRadius*` twin exists.
5. Hand-built `BoxShadow` lists.
6. A color getter that reads the platform brightness.
7. A new color token with no dark variant, or the same value in both themes without a contrast check.
8. Assuming the breakpoint helper is width-based on native platforms.

## Related skills

- `ui-components` — the widgets that consume these tokens
- `animations` — motion tokens live next to these
- `localization` — strings never belong in a style
