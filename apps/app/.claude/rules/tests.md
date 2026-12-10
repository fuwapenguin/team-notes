---
paths:
  - "test/**"
  - "integration_test/**"
---

# Test layer: must-read rules

Production code is assumed correct. If it is not, or it is untestable, stop and report it in the
main conversation: never change production code from a test file to make a test pass.

## Always
- Never hit a real backend project. Mocks, fakes or the emulator only.
- A test that cannot fail is worse than none. Test failure and boundary branches, not just the
  happy path. Never weaken an assertion to go green.
- Assert on exception types (`isA<X>()`), never on `.toString()` or message text.
- Test the public contract, never private methods.
- Fresh state per test (new fakes in `setUp`, cleared emulator in `beforeEach`).
- Collection names, function names, storage paths, error codes through the same constants as
  production code.
- `skip` only with a written reason and a linked issue, listed in your report.
- No PII in fixtures or log output.
- Cover every branch of services, repositories and controllers; add no test that asserts nothing new.

## Flutter
- Mocks only via `@GenerateNiceMocks` (or the mock library `pubspec.yaml` already uses); never
  hand-written. Regenerate with the FULL `dart run build_runner build --delete-conflicting-outputs`.
  Never `--build-filter`: on a cold builder cache it deletes every other generated file.
- After a full build, stage only the generated files your change needs, by name. Leave unrelated
  churn unstaged and mention it; never discard it with `git checkout --`.
- Missing test dependencies (`mockito`, `fake_cloud_firestore`, `firebase_auth_mocks`,
  `firebase_storage_mocks`): the first test that needs one adds it, resolved against pub.dev, and
  says so in the report.
- Riverpod: `ProviderContainer(overrides: [...])` + `addTearDown(container.dispose)`; never global
  providers. For an `AsyncNotifier`, assert the transition (loading -> data/error), not only the end
  state. Cover the unmounted path: dispose mid-flight, assert no state write followed.
- Riverpod 3: if `Override` does not resolve from the main barrel, build overrides inline, or
  import `package:flutter_riverpod/misc.dart` for `List<Override>`.
- Widget tests pump `MaterialApp` with the project's own delegate list (use it if one exists, not
  the generated `AppLocalizations.localizationsDelegates`) and resolve text via `ctx.loc`, never
  `find.text('literal')`. Prefer `find.byKey`. Screens with copy get a second assertion in the
  other locale of `en, nl`.
- A wrapper that renders another wrapper (password field -> text field) inflates `find.byType`
  counts. Target by key, tree index or `find.widgetWithText`.
- Error-path groups silence `debugPrint` in `setUpAll` and restore `debugPrintSynchronously` in
  `tearDownAll`; scope it to that group.
- Scoped controllers: a test switches the active tenant/project and asserts the state resets.
- Paginated methods: empty, first page + cursor (assert next-page doc IDs), last page without
  cursor; one malformed doc in a full page is skipped without ending pagination early; a second
  tenant's docs never appear; `searchTerms` queries return the expected IDs.
- Each feature spanning several services gets one golden-path test: fake Firestore/Auth/Storage at
  the bottom, real services via `ProviderContainer`, assert observable state, not call counts.
- Shipping web: no `dart:io` or `File` in tests; use `XFile` and `Uint8List`.

