---
paths:
  - "lib/presentation/**"
---

# Presentation layer: must-read UI rules

Deep detail lives in the `ui-components`, `styling-theming`, `riverpod-development`,
`flutter-clean-architecture` and `resilient-list-loading` skills. Where this file and
`CLAUDE.md` disagree, fix both.

## Wrappers, always
- Buttons, text fields, password fields, dialogs, cards, chips, dropdowns, switches, snack bars,
  network/Storage images and scaffolds go through the project's `Tn*` wrappers,
  never the raw Material widget. Exception: the wrapper's own implementation file.
- No wrapper for what you need: create it in `lib/presentation/widgets/<group>/` and migrate the
  existing raw call sites in the same change. Never wrap a wrapper.
- One `filled` (primary) button per screen. A destructive action is never `filled`. The button
  owns its loading/disabled state (`isLoading`, `isEnabled`): never add your own spinner or
  `IgnorePointer`.
- Icon-only buttons always carry a localized `tooltip:` (it is the screen-reader label). A missing
  tooltip is an a11y defect, not a style nit.
- Authenticated screens use the project scaffold (it drives responsive nav and role-based menus);
  login/forgot-password use the auth scaffold.

## Tokens, always
- Spacing, radius, elevation, icon size, breakpoints, motion durations/curves: the tokens in
  `lib/presentation/styling/`. No numeric `EdgeInsets`, `SizedBox`, `BorderRadius.circular(n)`,
  `elevation: n`, `MediaQuery...width < 600`, `Duration(...)` for animation.
- Colours and text: `context.color.*` / `context.textStyle.*`. No `Colors.*`, `Color(0x...)`,
  inline `TextStyle(fontSize:)`, or `Theme.of(context)` outside `styling/`.
- Never fade text with `withAlpha` on `onSurface` (fails WCAG AA 4.5:1); use a muted colour role.
- Reduced motion: every animation reads the platform setting (`MediaQuery.disableAnimationsOf`
  or the project hook) and renders its settled end state. Motion never carries meaning alone.
  Timers, debounce and cooldown durations are not motion.
- Check every new screen in light and dark theme. Touch targets at least 48x48dp; meaningful
  images and icons get a semantic label.

## Strings
Every visible string (labels, tooltips, semantics, snack bars, empty/error copy) goes through
`context.loc`. See the localization rule. One deliberate exception: `MaterialApp.title` comes from
the per-flavor `FlavorConfig.appTitle`, which must equal the Android launcher label; screens use the arb `appTitle`.

## Layering
- Widget -> Controller -> Service -> Repository. No `cloud_firestore`, `firebase_auth`,
  `firebase_storage`, `cloud_functions`, `firebase_messaging` import in widgets or controllers.
  A widget calling a service, or a controller calling a repository, is a rejected change.
- Never call `Firebase.initializeApp()` outside the flavor entry points.
- Controllers live in the same folder as their screen/widget, named `<Feature>Controller`.
- No business logic in `build()`; split widgets or move the logic to the controller.
- Tenant/scope ids (active company, project, business) come from their provider, are passed down
  explicitly, and switching them resets scoped state (auto-dispose, parameterised providers).
- Shipping web: no `dart:io` in shared code. `Uint8List`, `XFile`, or a stub/web file pair.
- Routing: `context.goNamed(RoutingNames.<x>.name)`; never a raw path string or `Navigator.push`.

## Widget state
If `flutter_hooks` is in `pubspec.yaml`: no local state -> `ConsumerWidget`; any local state ->
`HookConsumerWidget`. No `StatefulWidget`, `ConsumerStatefulWidget` or `StatefulBuilder` in new
code. Hooks run unconditionally at the top of `build()`, never in loops or callbacks.

## Async gaps: guard both lifetimes
- Widget: `if (!context.mounted) return;` after every await before using `context`. Never
  suppress `use_build_context_synchronously`.
- Controller (`Notifier`/`AsyncNotifier`): there is no `context` and no `ref.context`.
  Riverpod 3: `if (!ref.mounted) return;`. Riverpod 2: a `_mounted` flag cleared in
  `ref.onDispose`. Check the installed version in `pubspec.lock`.
- Placement: after error reporting, before the `state` write; before any post-await `state` read,
  `ref.read`, `ref.watch` or `ref.invalidate`. Read dependencies before the first await. When the
  method returns or rethrows, guard only the write. Guard keepAlive providers too.

## Async states and loading
- Every `AsyncValue` renders loading, empty, error and data. The error state is localized and
  retryable (`ref.invalidate`); never `Text(error.toString())`.
- A still-resolving tenant dependency renders loading, never an empty list.
- Long/paginated lists follow the `resilient-list-loading` skill (skeleton loader, unknown count
  hidden not `0`, failed `loadMore` keeps rows and offers retry).
- Region loaders use the project's loader widget. A raw `CircularProgressIndicator` only inside a
  button's `isLoading`, inline in a box of 24dp or less, or as a determinate gauge.

## Admin and destructive surfaces
Bulk imports show a per-row preview before commit. Destructive actions confirm in a dialog that
lists what cascades. Admin-only screens check the role at the route AND in the controller.

