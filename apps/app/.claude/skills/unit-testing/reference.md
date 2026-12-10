# Mockito API reference

Mockito 5.x (checked against 5.8.1). If the repo uses mocktail, the same ideas apply with
closure syntax: `when(() => mock.foo())`, `any()`, `any(named: 'x')`.

## `@GenerateNiceMocks`

```dart
import 'package:mockito/annotations.dart';

@GenerateNiceMocks([
  MockSpec<AuthRepository>(),
  MockSpec<ItemRepository>(),
])
import 'my_test.mocks.dart';
```

- One `MockSpec<T>()` per class to mock; annotation directly before the `.mocks.dart` import.
- Nice mocks return a legal placeholder for unstubbed calls (do not use that value for
  anything); classic `@GenerateMocks` mocks throw on unstubbed non-void calls.
- Regenerate with a full `dart run build_runner build --delete-conflicting-outputs`.
  Never `--build-filter`.

## Instantiation

```dart
late MockAuthRepository mockAuth;
setUp(() => mockAuth = MockAuthRepository());
```

Fresh mock per test; never reuse across tests.

## Stubbing

| Kind | Pattern |
|---|---|
| Sync return | `when(mock.getName()).thenReturn('Alice')` |
| Async return | `when(mock.fetchItem(id: 'abc')).thenAnswer((_) async => item)` |
| Stream return | `when(mock.items).thenAnswer((_) => Stream.value(list))` |
| Empty stream | `when(mock.events).thenAnswer((_) => const Stream.empty())` |
| Several events | `when(mock.events).thenAnswer((_) => Stream.fromIterable([a, b]))` |
| Throw sync | `when(mock.risky()).thenThrow(Exception('boom'))` |
| Throw async | `when(mock.fetchRemote()).thenAnswer((_) async => throw const NetworkException())` |
| Sequential | `when(mock.tick()).thenReturnInOrder([1, 2, 3])` |

`thenReturn` with a `Future` or `Stream` throws an `ArgumentError` in Mockito 5: always use
`thenAnswer` for async values. A stream stub must build a new stream per subscription, which
`thenAnswer` does.

## Argument matchers

| Matcher | Use |
|---|---|
| `any` | any positional arg |
| `anyNamed('name')` | any named arg (required for named params) |
| `argThat(matcher)` | custom matcher, e.g. `argThat(startsWith('admin'))` |
| `argThat(matcher, named: 'name')` | custom matcher on a named arg |
| `captureAny` / `captureAnyNamed('name')` | capture for later assertions |

Bare `any` on a named parameter compiles but does not match: use `anyNamed('param')`.

```dart
when(repo.save(item: argThat(isA<Item>().having((i) => i.name, 'name', 'Demo'), named: 'item')))
    .thenAnswer((_) async {});
```

## Verification

```dart
verify(mock.foo());                       // at least once
verify(mock.foo()).called(2);             // exactly
verify(mock.foo()).called(greaterThan(1));
verifyNever(mock.save(item: anyNamed('item')));
verifyInOrder([mock.start(), mock.doWork(), mock.finish()]);

final captured = verify(mock.save(item: captureAnyNamed('item'))).captured.single as Item;
expect(captured.name, 'Demo');

verifyNoMoreInteractions(mock); // brittle; only when the total call set is the invariant
```

## Reset

`reset(mock)` clears stubs and interactions; `clearInteractions(mock)` clears interactions
only. Prefer a fresh mock in `setUp`.

## Riverpod test patterns

| Pattern | When |
|---|---|
| `ProviderContainer(overrides: [...])` | service and controller tests |
| `ProviderScope(overrides: [...])` | widget tests |
| `addTearDown(container.dispose)` | always |
| `container.listen(p, (previous, next) {})` | keep an auto-dispose provider alive |
| `subscription.read()` | read state after an async flush |
| `await Future<void>.value()` | flush one microtask |
| `container.invalidate(p)` | force a rebuild |

In `flutter_riverpod` 3.x the main barrel does not export the `Override` type: build the
`overrides:` list inline, or import `package:flutter_riverpod/misc.dart` to name it.

## Common pitfalls

1. Bare `any` on named params.
2. `thenReturn(Future/Stream)`: throws; use `thenAnswer`.
3. Forgetting to regenerate `.mocks.dart` after adding a `MockSpec`.
4. Mocking the notifier under test instead of its dependencies.
5. `(_, __) {}` listen callbacks: analyzer warning; use `(previous, next) {}`.
6. Mocks in `integration_test/`: `build_runner` does not generate there by default.

Pin `mockito` in `pubspec.yaml`; update this file first if an upgrade changes these patterns.
