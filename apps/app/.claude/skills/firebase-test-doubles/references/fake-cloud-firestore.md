---
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://pub.dev/packages/fake_cloud_firestore https://pub.dev/packages/mock_exceptions"
---

# fake_cloud_firestore

An in-memory Firestore: no network, no emulator, no `Firebase.initializeApp`. Checked against
`fake_cloud_firestore` 4.3.0; confirm the installed version in `pubspec.lock` before relying
on a feature listed here.

## Hard rules

1. **`FakeFirebaseFirestore`, never `FirebaseFirestore.instance`**, in unit and widget tests.
2. **Fresh instance in every `setUp`.** A shared fake leaks state and gives order-dependent
   passes that flake on CI.
3. **Collection names from the project's constants** (e.g. `CollectionNames.items`, or
   `.name` if the constants are an enum), never a string literal.
4. **Seed `Timestamp`, not ISO strings**, wherever real Firestore returns a `Timestamp`.
5. **A green fake test proves nothing about security rules on queries, composite indexes or
   concurrency.** Those need the emulator (see "What it does not prove").
6. **Silence expected `debugPrint`** in error-path tests (pattern in `unit-testing`).

## Wiring

Repositories should take the SDK by constructor:

```dart
class FirestoreItemRepository implements ItemRepository {
  FirestoreItemRepository({required FirebaseFirestore firestore}) : _firestore = firestore;
  final FirebaseFirestore _firestore;
}
```

If the repository's provider hardcodes `FirebaseFirestore.instance` and there is no global
`firestoreProvider` to override, construct the repository directly with the fake:

```dart
late FakeFirebaseFirestore firestore;

setUp(() => firestore = FakeFirebaseFirestore());

test('getItem maps the document', () async {
  await firestore.collection(CollectionNames.items).doc('i1').set({...});
  final repo = FirestoreItemRepository(firestore: firestore);
  expect((await repo.getItem('i1'))?.id, 'i1');
});
```

Some older repositories take the instance positionally; pass the fake the same way the
production code passes the real instance.

To drive a **service** test off the fake, override the repository provider with a real
repository wrapping it. That gives an integration-shaped test with real mapping logic and no
mocks, which is where wiring bugs live:

```dart
final container = ProviderContainer(overrides: [
  itemRepositoryProvider.overrideWithValue(FirestoreItemRepository(firestore: firestore)),
  // or, if the project has one: firebaseFirestoreProvider.overrideWithValue(firestore),
]);
addTearDown(container.dispose);
```

## Seeding

```dart
await firestore.collection(CollectionNames.items).doc('i1').set({
  'id': 'i1',
  'ownerId': 'u1',
  'status': ItemStatus.active.name,
  'dateCreated': Timestamp.fromDate(DateTime.utc(2026, 1, 1)),
  'dateModified': Timestamp.fromDate(DateTime.utc(2026, 1, 2)),
});
```

- **The Timestamp trap.** If entities hold `DateTime` and production converts timestamps
  before `fromJson`, an ISO-string fixture passes a test that real data would fail, and hides
  the bug the test should catch. If the repository under test skips the conversion, the test
  must go red. If the entity has a converter that accepts both types, `Timestamp` is still the
  honest fixture.
- **Enums by `.name`**, written from the enum, so a rename breaks the test instead of drifting.
- For populated states, put a seeder in `test/helpers/` (batch writes from factory objects).

## Supported (4.3.0)

- `add` / `set` / `update` / `delete`, `get`, `snapshots()`, subcollections, `collectionGroup`.
- Batches and `runTransaction`.
- Queries: `where` (equality, comparisons, null checks, `arrayContains`, `whereIn`,
  `whereNotIn`), `FieldPath.documentId`, `orderBy`, `limit`, `limitToLast`, cursors
  (`startAt`, `startAfter`, `endAt`, `endBefore`, `startAfterDocument`).
  **Cursors work on exact matches only.**
- Composite filters `Filter.and` / `Filter.or`; aggregations `count()` and
  `aggregate(sum(...), average(...))`.
- `FieldValue.serverTimestamp()` (pass a `Clock` to the constructor for determinism),
  `FieldValue.delete()`, `increment`, `arrayUnion`, `arrayRemove`.
- `firestore.dump()` returns the whole in-memory tree as a string: print it when a test is
  confusing.

## Injecting exceptions

Exercise a repository's `catch` branch with `whenCalling` from `package:mock_exceptions`.
It is not re-exported by `fake_cloud_firestore` or `firebase_auth_mocks`: add `mock_exceptions`
to `dev_dependencies` (it is only transitive otherwise, and importing it trips the
`depend_on_referenced_packages` lint) and `import 'package:mock_exceptions/mock_exceptions.dart';`.

```dart
final doc = firestore.collection(CollectionNames.items).doc('i1');
whenCalling(Invocation.method(#set, null))
    .on(doc)
    .thenThrow(FirebaseException(plugin: 'firestore', code: 'unavailable'));

await expectLater(repo.saveItem(item), throwsA(isA<ItemSaveFailedException>()));
```

- Injection covers `DocumentReference` get / set / update / delete and `Query.get`
  (`.on(firestore.collection(...))`). For other calls, mock the repository interface one
  layer up instead.
- Assert the mapped domain exception **type**. If the project's error-code helper maps only
  some codes to typed exceptions, check which before asserting a specific type.
- **Registrations are never cleared.** `whenCalling` stores the throw in a global registry
  keyed by the target object for the rest of the test file. Register only on objects created
  inside the test (or its `setUp`), never on a top-level shared instance, or the throw leaks
  into later tests.

## Linking auth and security rules

```dart
final auth = MockFirebaseAuth(mockUser: MockUser(uid: 'u1'), signedIn: true);
final firestore = FakeFirebaseFirestore(
  authObject: auth.authForFakeFirestore,
  securityRules: rulesSource, // optional; default allows everything
);
```

Rules evaluation is partial: only `DocumentReference` get / set / update / delete are
checked, not batches, collection reads or queries, and timestamps / durations in rules are
not supported. A rules suite still belongs on the emulator (`@firebase/rules-unit-testing`).

## Streams

```dart
test('watchItems emits the new item', () async {
  final stream = repo.watchItems(ownerId: 'u1');
  final expectation = expectLater(stream, emitsInOrder([
    isEmpty,
    hasLength(1),
  ]));
  await firestore.collection(CollectionNames.items).doc('i1').set({...});
  await expectation;
});
```

- Set up the expectation before the write, then await it. Do not wait with
  `Future.delayed`: use `expectLater`, `pumpEventQueue()` or, in widget tests, `tester.pump()`.
- Cancel manual subscriptions with `addTearDown(sub.cancel)`.
- Worth writing for every per-user stream: seed a **second** user's document and assert it is
  absent. That catches a query that forgot its owner filter.
- Widget tests with a `StreamBuilder` on `snapshots()`: pump explicitly (`await tester.pump();`
  twice) rather than `pumpAndSettle`, which can hang on a live stream.

## What it does not prove

- **Security rules on queries, batches and collection reads**, and any rule using timestamps.
- **Composite index requirements.** A query that needs an index runs fine here.
- **Query semantics that differ from production** (`orderBy` with inequality filters, `!=`,
  range filters): treat a pass as weak evidence and confirm on the emulator.
- **Transaction contention.** There is no real concurrency, so races do not reproduce.
- **Vector search (`findNearest`)**: not implemented in 4.3.0. Mock the repository at the
  service level for code that depends on it.
- Query result limits, pagination cost, exact SDK error behaviour beyond what you inject.

Say so in a test report rather than implying coverage you do not have.

## Never

- Share a fake across tests, or register `whenCalling` on a shared object.
- Use a collection-name literal.
- Seed an ISO string where Firestore would return a `Timestamp`.
- Conclude anything about rules, indexes or concurrency from a green fake test.

## Related

`firebase-auth-mocks.md` (`authForFakeFirestore`), skill `unit-testing` (harness, debugPrint
silencing), project skills for collection constants, error mapping and security rules, if installed.
