# Styling reference

Structure and **starter values** for `lib/presentation/styling/`. The project's own files are the
source of truth once they exist: cross-check before quoting a value. Brand colors are never in this
file — they are defined per project.

## Files

| File | Holds |
|---|---|
| `app_theme.dart` | `AppTheme.light` / `AppTheme.dark`, `AppThemeContext` (`context.color`, `context.transparent`), `AppColorsScheme` |
| `text_style_theme.dart` | the `TextTheme` (font family, sizes, weights) |
| `text_style_context.dart` | `context.textStyle` (if not in `app_theme.dart`) |
| `spacing_styles.dart` | `SpacingStyles` |
| `radius_styles.dart` | `RadiusStyles` |
| `elevation_styles.dart` | `ElevationStyles` |
| `icon_size_styles.dart` | `IconSizeStyles` |
| `breakpoint_styles.dart` | `BreakpointStyles` (or a `ScreenBreakpoints` helper) |
| `shadow_styles.dart` | `AppShadowStyles` presets + the shadow helper |
| `motion_styles.dart` | `MotionDurations`, `MotionCurves` (see the `animations` skill) |

## `SpacingStyles` (8dp grid)

| Token | Starter | Use |
|---|---:|---|
| `extraSmallSpacing` | 4 | elements that belong together (icon-to-text, chip internals) |
| `smallSpacing` | 8 | grouped elements, form-field gaps |
| `mediumSpacing` | 16 | a new section inside a card or container |
| `containerPadding` | 16 | padding inside cards, containers and the page gutter |
| `largeSpacing` | 24 | between cards or major blocks |
| `extraLargeSpacing` | 32 | heavy separation, header-to-content |
| `hugeSpacing` | 48 | empty-state and hero padding |
| `colossalSpacing` | 64 | full-bleed hero sections |
| `bottomNavigationBarSpacing` | height of your bottom bar | clearance under a fixed bottom navigation bar |

## `RadiusStyles`

| Double | Starter | `BorderRadius` twin | Use |
|---|---:|---|---|
| `radiusSmall` | 4 | `borderRadiusSmall` | tooltips, checkboxes, tiny tags |
| `radiusMedium` | 8 | `borderRadiusMedium` | buttons, chips, small cards |
| `radiusLarge` | 16 | `borderRadiusLarge` | cards, dialogs, sheets |
| `radiusExtraLarge` | 32 | `borderRadiusExtraLarge` | hero cards, pill actions |
| `radiusFull` | 999 | `borderRadiusFull` | pills, round badges |

Add intermediate steps (2, 12, 24) only when the design system has them.

```dart
abstract final class RadiusStyles {
  static const double radiusMedium = 8;
  static const BorderRadius borderRadiusMedium =
      BorderRadius.all(Radius.circular(radiusMedium));
  // ...
}
```

## `ElevationStyles`

| Token | Starter | Use |
|---|---:|---|
| `none` | 0 | flat surfaces |
| `small` | 2 | inactive cards, selected chips |
| `medium` | 3 | primary buttons, active elements |
| `large` | 4 | modal cards, sticky headers |
| `extraLarge` | 8 | dialogs, top-of-stack overlays |

## `IconSizeStyles`

| Token | Starter | Use |
|---|---:|---|
| `extraSmallIcon` | 12 | inline hints, dense UI |
| `smallIcon` | 16 | list leading icons, chip avatars; pairs with body text |
| `mediumIcon` | 24 | Material default, button icons; pairs with labels |
| `largeIcon` | 32 | feature icons, empty states |
| `extraLargeIcon` | 48 | hero icons, large avatars |

## Breakpoints

Two shapes are in use; pick one per project and document its semantics.

Width constants (use with `LayoutBuilder` or `MediaQuery.sizeOf`):

| Token | Starter |
|---|---:|
| `mobile` | 600 |
| `tablet` | 1024 |
| `desktop` | 1440 |
| `maxContentWidth` | 1440 |

Material 3 window classes with a fallback helper:

```dart
abstract final class ScreenBreakpoints {
  static const double compact = 600;
  static const double medium = 840;
  static const double large = 1200;
  static const double extraLarge = 1600;

  static Widget getScreenWidget({
    required BuildContext context,
    required Widget mobile,
    Widget? tablet,
    Widget? desktop,
  }) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= large) return desktop ?? tablet ?? mobile;
    if (width >= compact) return tablet ?? mobile;
    return mobile;
  }
}
```

If your helper gates on `kIsWeb` before looking at width, write that down in this skill: it means a
native tablet always gets the mobile layout.

## Theme skeleton

```dart
abstract final class AppTheme {
  static ThemeData get light => ThemeData(
        useMaterial3: true,
        colorScheme: const ColorScheme.light(
          primary: _brandPrimary,        // define in your project
          onPrimary: _onBrandPrimary,
          secondary: _brandSecondary,
          onSecondary: _onBrandSecondary,
          tertiary: _brandTertiary,
          onTertiary: _onBrandTertiary,
          surface: _surfaceLight,
          onSurface: _onSurfaceLight,
          onSurfaceVariant: _onSurfaceVariantLight,
          outline: _outlineLight,
          outlineVariant: _outlineVariantLight,
          error: _errorLight,
          onError: _onErrorLight,
          shadow: _shadow,
        ),
        textTheme: TextStyleTheme.primary,
        scaffoldBackgroundColor: _backgroundLight,
        appBarTheme: const AppBarTheme(/* configured once here */),
      );

  static ThemeData get dark => ThemeData(/* same slots, dark values */);
}
```

Fill every slot with the brand's values in the project; every `on*` color must meet contrast
against its partner (4.5:1 for text).

## Semantic color slots (`AppColorsScheme`)

| Accessor | Meaning |
|---|---|
| `success` | saved, confirmed, completed |
| `warning` | non-critical issue |
| `caution` / `danger` | destructive actions, risk chips |
| `info` | informational status (e.g. "sent") |
| `pending` | awaiting external action, neutral |
| `notice` | needs the user's attention (e.g. submitted, awaiting review) |
| `progress` | milestone reached, not complete |
| `inProgress` | long-running operation |
| `errorMuted` | soft error for non-active states (e.g. cancelled) |
| `pendingMuted` | soft pending for unclear states (e.g. unknown) |
| `border` / `borderSubtle` | standard and low-alpha borders |
| `disabled` | disabled tint |
| `overlay` / `blurColor` | scrim behind dialogs, sheets, loading overlays |

Each accessor returns a light and a dark value based on the `ColorScheme`'s own `brightness`.

## Shadow presets (`AppShadowStyles`)

Each preset holds `blurRadius`, `spreadRadius`, `offset` and an `alpha` applied to
`context.color.shadow` (overridable with a base color). Typical presets: `card`, `subtleCard`,
`tile`, `navigationRail`. Values are design decisions for the project.
