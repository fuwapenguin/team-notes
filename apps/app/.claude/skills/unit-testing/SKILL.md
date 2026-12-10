---
name: unit-testing
description: Unit, service, controller and widget test conventions for a Flutter + Riverpod + Firebase app — test layout mirroring lib/, Mockito @GenerateNiceMocks (or mocktail), ProviderContainer overrides, asserting AsyncLoading -> AsyncData/AsyncError transitions, the listen-don't-await error pattern, localized widget assertions in every locale, silencing expected debugPrint, and widget-test timing traps. Use whenever writing or reviewing anything under test/.
---

# Unit testing

Team Notes unit and widget tests run with `flutter test`. They pair `flutter_test`
with a mocking library and Riverpod `ProviderContainer` overrides. This skill is the how-to;
the `testing` agent holds the coverage contract (happy path + every failure branch, no skips).

## Start here: check what exists

Before the first test, read `pubspec.yaml` and `test/`. Many repos have only a
`test/widget_test.dart` stub. If test dependencies are missing, the usual set is:

```yaml
dev_dependencies:
  flutter_test: { sdk: flutter }
  build_runner: <current>
  mockito: <current>              # or mocktail, if the repo already uses it
  fake_cloud_firestore: <current>
  firebase_auth_mocks: <current>
  firebase_storage_mocks: <current>
```

Resolve versions on pub.dev for the project's Flutter SDK; never paste versions from memory.
The `testing` agent cannot edit `pubspec.yaml`: it reports the needed change and the main
session makes it. If the project pins its SDK with a wrapper (`fvm`), use it for every
`flutter` / `dart` call.

## Hard rules

1. **Folder mirror.** `test/` mirrors `lib/`: `lib/foo/bar.dart` is tested in
   `test/foo/bar_test.dart`. Exceptions: journeys (`test/journeys/`), goldens
   (`test/golden/`), accessibility (`test/accessibility/`); see those skills.
2. **Generated mocks, never hand-written** (Mockito): `@GenerateNiceMocks`, not the classic
   `@GenerateMocks`. Mockito's docs call `@GenerateNiceMocks` the recommended API; classic
   mocks throw on unstubbed non-void calls. Exception: `integration_test/` (see
   `integration-testing`). If the repo uses mocktail, follow it (see below); do not mix both.
3. **Mock the interface**, not the implementation, wherever one exists.
4. **Fresh mocks, fakes and containers per test** (`setUp`), disposed in teardown.
5. **Never hardcode user-facing strings** in assertions; resolve them from the localisation
   layer and check every locale in en, nl.
6. **Assert exception types, never `.toString()` or messages.**
7. **Collection names, route paths, error codes from the project's constants**, never literals.
8. **No real Firebase, no network, no `dart:io` in tests** when the app ships to web (use
   `XFile` / `Uint8List`).
9. **Test data from factories** in a shared helpers file (`test/helpers/`), not ad-hoc literals.
10. **Never change production code to make a test pass.** Report and stop.

## Coverage

Cover every branch of services, repositories and controllers: public methods, validation
branches, loading / error / success states, edge cases, `FocusNode` triggers and lifecycle
callbacks. Do not skip a path because it is "harder": most yield to `tester.pump()`,
`ProviderContainer` or a mocked dependency. Measure with `flutter test --coverage`.
Percentage targets per layer are a project decision; the branch rule is not.

Acceptable exclusions: generated code (`.g.dart`, `.freezed.dart`, `.mocks.dart`), `main*.dart`
flavor entry points, pure UI constants.

## Mock generation (Mockito)

```dart
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';

@GenerateNiceMocks([
  MockSpec<ItemService>(),
  MockSpec<ItemRepository>(),
])
import 'item_controller_test.mocks.dart';
```

- Put the annotation directly above the generated-mocks import.
- Regenerate with a **full** build: `dart run build_runner build --delete-conflicting-outputs`.
  **Never pass `--build-filter`**: on a cold builder cache it deletes every other generated
  file in the repo.
- Commit `.mocks.dart` files unless the repo gitignores generated code.
- Mockito only processes annotations under `test/` by default.

Stubbing and verification tables, matchers and pitfalls: [reference.md](reference.md).
The one gotcha that bites most: **named parameters need `anyNamed('name')`**; bare `any`
on a named parameter does not match.

### mocktail (if the repo uses it)

```dart
class MockItemRepository extends Mock implements ItemRepository {}

setUpAll(() => registerFallbackValue(FakeItem())); // for any() on custom types
when(() => repo.getItem(any())).thenAnswer((_) async => item);
verify(() => repo.getItem('i1')).called(1);
```

No codegen. Custom types used with `any()` need `registerFallbackValue`.

## The four test shapes

### 1. Repository: real fake, no mocks

Repositories should take their SDK handle by constructor
(`FirestoreItemRepository({required FirebaseFirestore firestore})`), so the fakes drop in.
If the repository's provider hardcodes `FirebaseFirestore.instance` and no global
`firestoreProvider` exists, construct the repository directly in the test.

```dart
late FakeFirebaseFirestore firestore;
setUp(() => firestore = FakeFirebaseFirestore());

test('getItem maps a document to an Item', () async {
  await firestore.collection(CollectionNames.items).doc('i1').set({
    'id': 'i1',
    'ownerId': 'u1',
    'dateCreated': Timestamp.fromDate(DateTime.utc(2026, 1, 1)), // Timestamp, not a String
  });
  final repo = FirestoreItemRepository(firestore: firestore);
  expect((await repo.getItem('i1'))?.id, 'i1');
});
```

**The fixture trap:** if production converts `Timestamp` to `DateTime` before `fromJson`,
seed `Timestamp` values. An ISO-string fixture passes a test that real Firestore data would
fail. If the repository forgets the conversion, the test must go red. If the entity uses a
converter that accepts both, either works, but `Timestamp` is what Firestore returns. Details
in `firebase-test-doubles`.

### 2. Service: mock the repository, read through `ProviderContainer`

```dart
final container = ProviderContainer(
  overrides: [itemRepositoryProvider.overrideWithValue(mockRepo)],
);
addTearDown(container.dispose);

final service = container.read(itemServiceProvider);
await service.updateItem(item);

verify(mockRepo.updateItem(item)).called(1);
verifyNever(mockRepo.createItem(any));
```

- Override **every** provider the service reads. An un-overridden repository provider falls
  back to the real one, which reaches for `FirebaseFirestore.instance` and fails.
- `verifyNever` on the neighbouring method catches the copy-paste that calls create instead
  of update.
- For an integration-shaped service test with real mapping logic, override the repository
  provider with a real repository wrapping a `FakeFirebaseFirestore`.

### 3. Controller: assert the transition

```dart
final states = <AsyncValue<Item?>>[];
container.listen(
  itemControllerProvider,
  (previous, next) => states.add(next),
  fireImmediately: true,
);

when(mockService.updateItem(any)).thenThrow(ItemUpdateFailedException());
await container.read(itemControllerProvider.notifier).save(item: item);

expect(
  states.map((s) => s.runtimeType),
  containsAllInOrder([AsyncLoading<Item?>, AsyncError<Item?>]),
);
expect(states.last.error, isA<ItemUpdateFailedException>());
```

Assert the **transition**, not only the terminal state: a controller that forgot its
`AsyncLoading` hides there. Controllers using `AsyncValue.guard` produce the same sequence.

**Disposal guard.** If the controller guards writes after an `await` (`ref.mounted` in
Riverpod 3, or a local `_mounted` flag set from `ref.onDispose` in Riverpod 2), dispose the
container while the future is in flight and assert no state write followed. Otherwise
nothing proves the guard exists.

### 4. Widget: localized, every locale

```dart
Future<void> pump(WidgetTester tester, {Locale locale = const Locale('en')}) =>
    tester.pumpWidget(ProviderScope(
      overrides: [itemServiceProvider.overrideWithValue(mockService)],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light, // if widgets read the theme
        home: const ItemDetailScreen(),
      ),
    ));

await pump(tester);
await tester.pumpAndSettle();

final loc = AppLocalizations.of(tester.element(find.byType(ItemDetailScreen)));
expect(find.text(loc.itemDetailsTitle), findsOneWidget);
```

- If the project defines its own delegate list (grep for one), use it instead of the generated
  `AppLocalizations.localizationsDelegates`; the generated list can miss delegates that custom
  widget libraries need.
- Prefer `find.byKey(...)` where a stable key exists.
- Run screens with real copy through every locale in en, nl, and assert at least one
  rendered string differs between two locales so a silent fallback fails the test.
- A shared `testWrapper({required Widget child, List overrides})` in `test/helpers/` keeps
  delegates, locales and theme in one place.

## Async notifier errors: listen, don't await

For an `AsyncNotifier` whose `build` throws, `await container.read(provider.future)` can hang
until the 30-second test timeout (the auto-dispose cycle plus an unresolved future). Keep the
provider alive and read the state instead:

```dart
final subscription = container.listen(itemsProvider, (previous, next) {});
when(mockRepo.fetchAll()).thenAnswer((_) async => throw const ItemFetchException());

await Future<void>.value(); // one microtask tick; never await the provider future here

final state = subscription.read();
expect(state.hasError, isTrue);
expect(state.error, isA<ItemFetchException>());
```

Name the callback parameters (`(previous, next) {}`), not `(_, __) {}`: the analyzer flags
multiple unused `_` names. Awaiting `.future` is fine for success paths.

## Error-path tests: silence expected `debugPrint`

Repositories that log before rethrowing pollute output. Silence only where failures are
expected, and restore the original:

```dart
group('error path', () {
  final original = debugPrint;
  setUpAll(() => debugPrint = (String? message, {int? wrapWidth}) {});
  tearDownAll(() => debugPrint = original);

  test('rethrows a typed exception when the repository fails', () async {
    when(mockRepo.getItem(any)).thenThrow(ItemNotFoundException());
    await expectLater(service.getItem('i1'), throwsA(isA<ItemNotFoundException>()));
  });
});
```

- Per-test silencing: `try { ... } finally { debugPrint = original; }`.
- Inside `try`, **`await expectLater(...)`** an async throw. A bare `expect(() => future, throwsA(...))`
  is not awaited, so `finally` restores `debugPrint` before the future fails.
- In a `testWidgets`, restore **inside the test body**. `addTearDown` / `tearDown` run after the
  binding checks its invariants, and the test fails with "The value of a foundation debug
  variable was changed by the test".
- If the project maps error codes to typed exceptions (an error-code helper), check which codes
  map to a typed exception and which fall back to a bare `Exception`; assert accordingly.

## Widget-test timing traps

- **Closing a dialog needs a plain `pump()` before the timed one.** The reverse animation
  starts on the first frame after `pop()`: `await tester.pump(); await tester.pump(const Duration(seconds: 1));`.
- **Pending gesture timers.** A tap on a game / canvas widget (e.g. a Flame `GameWidget`) can
  start a short gesture countdown. If the tap navigates away, pump past it before the test ends
  (`await tester.pump(); await tester.pump(const Duration(milliseconds: 100));`) or the test
  fails with "A Timer is still pending even after the widget tree was disposed".
- **Ambiguous text.** Text that also appears outside the widget under test makes `find.text`
  ambiguous: scope with `find.descendant(of: find.byType(MyWidget), matching: ...)`.
- **Persistent streams and spinners** never settle: `pumpAndSettle` times out. Pump explicit
  frames or durations.
- `pump()` alone does not wait for async work; use `pumpAndSettle()` (or explicit pumps) when
  the assertion depends on it.
- Time-dependent logic (debounce, expiry, timers) uses `fake_async`, never real sleeps.

## `MemoryImage` and image bytes

Arbitrary bytes (`Uint8List.fromList([0, 1, 2, 3])`) make Flutter's codec throw
`Invalid image data`. Use a valid 1x1 transparent PNG from a shared helper
(`test/utils/test_image_data.dart`); the byte list is in [examples.md](examples.md).

## Prove a regression test can fail

A test for a bug fix must fail on the old code. Size the scenario so the branch under test
actually runs (a 10-second simulation never reaches logic that only triggers after 45 seconds).
The red-check means temporarily reverting the fix in production code, which the `testing`
agent may not do: the main session does it, runs the one test (`--plain-name`), confirms red,
then restores the exact edit. Never restore with `git checkout -- <file>`: it also discards
any other uncommitted work in that file.

## Never

- Hit real Firebase or the network.
- Share a fake, mock or container across tests.
- Leave `skip:` without an approved follow-up condition and linked issue.
- Assert implementation details instead of behaviour, or 10 unrelated things in one test.
- Mock the notifier under test; override its dependencies instead.
- Log or assert on real personal data; fixtures use obviously fake values.

## Running

```bash
flutter test                                    # whole suite
flutter test test/data/services/item_service_test.dart
flutter test --plain-name 'rethrows a typed exception'
flutter test --coverage
dart run build_runner build --delete-conflicting-outputs   # regenerate mocks
```

## Related skills

- Templates: [examples.md](examples.md). Mockito API: [reference.md](reference.md).
- `firebase-test-doubles` (Firestore, Auth, Storage and Google Sign-In doubles).
- `journey-testing` (router + redirects), `golden-testing`, `accessibility-testing`,
  `integration-testing`, `patrol-testing`.
- Project skills such as `riverpod-development`, `error-handling`, `localization`, if installed.
