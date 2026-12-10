---
name: accessibility-testing
description: Accessibility tests for a Flutter app — asserting real screens meet Flutter's built-in WCAG-aligned guidelines (Android and iOS tap-target size, labelled tappables, text contrast >= 4.5:1) in the normal test gate, with the ensureSemantics handle, both themes, and the three common fixes (contrast token, tap-target padding, MergeSemantics / localized tooltips). Use when adding a test under test/accessibility/ or when a meetsGuideline assertion fails.
---

# Accessibility testing

Accessibility tests assert that a rendered screen meets Flutter's built-in, WCAG-aligned
guidelines. They catch regressions no assertion-based widget test sees: a too-small icon button,
an unlabelled tappable, low-contrast text. Unlike goldens they are **deterministic and
platform-stable**, so they run in the **normal `flutter test` gate** (pre-push and PR): no
tag, no exclusion, no separate CI job.

## Bootstrapping

If `test/accessibility/` does not exist, the first screen that needs an a11y test creates
`test/accessibility/<feature>_accessibility_test.dart` in the shape below. Good first candidates
are public-facing, self-contained screens (login, accept terms, verify email). Record the
reference file in the project copy of this skill.

## The four guidelines

```dart
testWidgets('accept terms screen meets a11y guidelines (light)', (tester) async {
  final handle = tester.ensureSemantics(); // required: guidelines read the semantics tree
  await tester.pumpWidget(buildRoot(theme: AppTheme.light));
  await tester.pump(); // or pumpAndSettle if the screen settles

  await expectLater(tester, meetsGuideline(androidTapTargetGuideline)); // >= 48x48 dp
  await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));     // >= 44x44 dp
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline)); // every tap node labelled
  await expectLater(tester, meetsGuideline(textContrastGuideline));     // >= 4.5:1 (WCAG AA)
  handle.dispose();
});
```

## Harness shape

- `MaterialApp` with the app theme, run once with the light theme and once with the dark theme
  (contrast differs per theme), plus the project's localisation delegates and supported locales.
- A `ProviderScope` whose overrides replace services with fakes: `extends Fake implements
  AuthService`, exposing only the getters the screen reads on first build (e.g. cooldown
  seconds).
- Global config the screen reads (flavor config for terms / privacy links) set in `setUpAll`.
- In `flutter_riverpod` 3.x the barrel does not export `Override`: build the `overrides:` list
  inline (let it infer), or import `package:flutter_riverpod/misc.dart` to name the type.
- Screens with non-settling loaders: pump fixed frames instead of `pumpAndSettle`.
- Same harness shape as the golden layer: share the root builder in `test/helpers/`.

## The three fixes you will reach for

1. **Text contrast < 4.5:1 → use a real colour token.** Alpha-faded text such as
   `onSurface.withAlpha(150)` typically composites to about 3.4:1 and fails AA. Use a colour-scheme
   role (`onSurfaceVariant`) or a named muted-text token in the app theme that clears AA in both
   themes. Contrast is measured on solid Ahem glyphs, so a failure is a genuine colour-pair
   failure regardless of the real font. Never reintroduce faded alpha for text.
2. **Tap target < 48 dp → pad the tappable.** A bare text or icon tappable is often about 40 dp
   tall. Wrap its child in vertical `Padding` with a spacing token and set
   `behavior: HitTestBehavior.opaque` so the padding is tappable.
3. **Unlabelled tappable.** For an icon-only action, pass a localized `tooltip:` (if the app's
   icon-button wrapper makes `tooltip` optional, nothing else forces it; the test does). For a
   bare control beside a visible label (a `Checkbox` plus text), wrap both in `MergeSemantics` so
   they become one labelled node, instead of inventing a separate `Semantics(label:)` string.

## Hard rules

1. **Location:** `test/accessibility/`. No tag; these run in the default suite.
2. **One `ensureSemantics()` handle per test**, disposed at the end. Without it guidelines fail
   or throw.
3. **Never suppress a real finding.** Fix the UI. Do not drop a guideline, widen a tolerance or
   `skip:` the test to go green. If a guideline genuinely does not apply to a screen, write why in
   the test.
4. **Pump real screens, not synthetic widgets**: the value is the actual screen's targets, labels
   and contrast.
5. **Localized labels only.** Every `Semantics(label:)` and `tooltip:` string comes from the
   localisation layer, with entries for every locale in en, nl.
6. **Reduced motion** is a UI rule the guidelines do not measure: cover it with a widget test that
   sets `MediaQueryData(disableAnimations: true)` when a screen animates.

## Coverage posture

Expect the first runs to find real violations (icon buttons without tooltips, faded-alpha text).
That is the point. Replicate the pattern screen by screen, public-facing and customer-facing
screens first, internal or dev-only screens last.

## Related skills

`golden-testing` (a contrast fix re-baselines goldens), `unit-testing`, `android-mcp` (the same
semantics tree is what device automation sees), project styling, UI-component and localisation
skills if installed.
