---
name: go-router-navigation
description: GoRouter navigation for Team Notes — router as a Riverpod provider, route-name constants, redirect guards (auth / onboarding / access gates) without loops or first-frame races, StatefulShellRoute tabs, go vs push, deep links that load their own state, and web path URLs. Use when adding a route, a redirect guard, a shell/tab, or handling a deep link.
---

# GoRouter navigation

Declarative routing with `go_router`, in `lib/presentation/routing/`. Check the installed
`go_router` version in `pubspec.lock` before relying on an API; it has had breaking majors.

## Structure

- `app_router.dart` — the `GoRouter`, exposed as a **keepAlive Riverpod provider** so redirect guards
  can read app state.
- `routing_names.dart` — every route name and path as a constant. No magic path strings anywhere
  else.
- Tabs / persistent bottom navigation use a `StatefulShellRoute` (one branch per tab, each keeps its
  own stack).

## Rules

- Paths and names only via `routing_names.dart` constants.
- `context.go(...)` replaces the location (top-level destinations, after login);
  `context.push(...)` stacks (detail pages that pop back).
- Prefer named navigation (`context.goNamed` / `pushNamed`) with path parameters over building path
  strings by hand.
- Widgets never decide access; guards do.
- Page transitions go through the shared transition helper (see `animations`).

## Redirect guards

A guard (signed-in, onboarding finished, account approved, an age or consent gate) lives in the
router's `redirect`. It reads state with `ref.read` — reactivity comes from `refreshListenable`, not
from `watch`:

```dart
redirect: (context, state) {
  final location = state.matchedLocation;
  if (location == RoutingNames.splash) return null; // bootstrap decides
  final passed = ref.read(accessGateControllerProvider); // synchronous bool
  final atGate = location == RoutingNames.gate;
  if (!passed && !atGate) return RoutingNames.gate;
  if (passed && atGate) return RoutingNames.home;
  return null;
},
refreshListenable: gateRefresh, // a ValueNotifier the provider updates via ref.listen
```

- **No redirect loops.** The `atGate` checks are what stop gate ↔ app ping-pong. Every guard needs
  both directions: send the outsider to the gate, and send someone who already passed away from it.
- **No first-frame race.** If the guard's state is synchronous, there is none. If it is async (auth
  restoring, profile loading), keep the user on the splash/bootstrap route while it is loading and
  decide only once it has a value — never redirect on a loading state as if it were "signed out".
- Order guards from most to least fundamental (signed in → onboarded → gated feature) and return the
  first redirect.
- A compliance gate (age, consent) covers **every** route that shows gated content, including deep
  links. Re-check it per session as the rules require.

## Deep links

A link such as `/items/:itemId` or a QR code that encodes a route can arrive cold, with no session
and no loaded state:

- The guards still apply first (a cold link to gated content goes through the gate, then on).
- The route's screen loads what it needs from the path parameters itself, with loading and error
  states. Never assume state a previous screen would have set.
- Validate path parameters; an unknown id shows a not-found state, not a crash.
- Return the user to the original target after the gate (carry it in a query parameter such as
  `from`, and validate it is an internal path).

## Web

When the app targets the web, call `usePathUrlStrategy()` in `main()` so URLs are clean and
shareable (no `#`). Every route must survive a browser reload on its own URL.

## Testing

- Unit-test the redirect as a function of state: each guard in both directions, plus the "already
  at the gate" case.
- Widget-test a cold deep link: it reaches the gate when required and the target screen loads its
  own data afterwards.

## Checklist

- [ ] New route registered with a `routing_names.dart` constant
- [ ] Guards cover it; no redirect loop; loading state does not redirect
- [ ] `go` vs `push` chosen deliberately
- [ ] Deep-link entry loads its own state with loading / error / not-found UI
- [ ] Works after a web reload on its own URL (if web is a target)

## Related skills

- `animations` — page transitions
- `riverpod-development` — providers the guards read
- `authentication-flow` — the signed-in guard
