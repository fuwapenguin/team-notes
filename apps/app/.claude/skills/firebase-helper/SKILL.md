---
name: firebase-helper
description: Flutter repository-layer Firebase conventions for Team Notes — Timestamp/DateTime converters on Freezed models, server timestamps on writes, doc-id handling, null-safe document reads, Firebase error code to typed domain exception mapping (Firestore, Storage, Auth, callable details codes), collection-name constants, callable region, and protected firebase_options files. Use when writing or reviewing any repository that reads from or writes to Firebase, maps a Firebase or backend error, or adds a date field to a model.
---

# Firebase helpers (repository layer)

A small helper class (conventionally `lib/data/helpers/firebase_helper.dart`) plus model converters hold the Firebase utilities every repository needs. Verify what actually exists in this project before relying on a method name below: grep the helper file and `lib/data/helpers/`.

**Repositories are the only callers.** Services, controllers and widgets never import the Firebase SDK or this helper; the domain and presentation layers stay Firebase-free.

## Timestamps: converters on the model

Annotate every date field on a Freezed model that (de)serialises through Firestore:

```dart
@freezed
sealed class Item with _$Item {
  @JsonSerializable(explicitToJson: true)
  const factory Item({
    required String id,
    @TimestampConverter() required DateTime dateCreated,
    @TimestampConverter() required DateTime dateModified,
    @NullableTimestampConverter() DateTime? dateCompleted,
  }) = _Item;

  factory Item.fromJson(Map<String, dynamic> json) => _$ItemFromJson(json);
}
```

Converter rules:

- Every `DateTime` field gets `@TimestampConverter()`; every `DateTime?` gets `@NullableTimestampConverter()`.
- Converters apply per field, not per tree: nested Freezed sub-models need their own annotations, and any class containing nested Freezed objects needs `@JsonSerializable(explicitToJson: true)` so `toJson` cascades.
- `fromJson` accepts `Timestamp`, `DateTime` and ISO-8601 `String` (cache, tests, legacy data) and throws on anything else; it never silently invents a date.
- Never call `DateTime.parse()` directly on Firestore data.
- Reference implementation and tests: [converters.md](converters.md).

Legacy runtime walk: some projects call `FirebaseHelper.convertTimestamps(data:)` (mutates the map in place, returns `void`) or a per-repository `dateFields` loop before `fromJson`. That approach is fragile (one missed call or one new date field not added to the list = runtime `TypeError`), handles reads only, and its fallback to epoch 0 shows "1 Jan 1970" in the UI. Do not mix it with converters inside one model. If the project still uses it, follow it consistently and propose migrating to converters as a separate change; never reimplement the recursion in a repository.

## Writing timestamps

Server-owned dates use the server clock:

```dart
await _firestore.collection(Collections.items).doc(item.id).set({
  ...item.toJson()..remove('id'),
  'dateCreated': FieldValue.serverTimestamp(),   // create only
  'dateModified': FieldValue.serverTimestamp(),  // every write
});
```

- Override the converter's client-clock value with `FieldValue.serverTimestamp()` after `toJson()`; a `serverTimeStamp()` helper wrapper is fine.
- Set `dateCreated` only on the first write; always update `dateModified`.
- Never `DateTime.now()` for a server-side field, and never mix client and server clocks in one document: ordering becomes undefined and the client clock is not trustworthy.
- `serverTimestamp()` is a sentinel. A doc read back before the server resolves it has `null` in that field (or an estimate, depending on `ServerTimestampBehavior`). Code that writes then re-reads must tolerate that or check `snapshot.metadata.hasPendingWrites`.
- `dateTimeToTimestamp(DateTime)` is only for write-only partial `.update()` maps that bypass a model.

## Document ids and null safety

- Firestore data does not include the doc id. Spread it in on read: `Item.fromJson({...doc.data()!, 'id': doc.id})`.
- Strip `id` on write; the doc id is the identity. For new docs use `collection.doc()` and set the generated id.
- Check `doc.exists` (and `doc.data() != null`) before `doc.data()!`. Return `null` or throw a typed not-found exception; never let a null-assert crash.
- Never assume a field exists: nullable fields or Freezed `@Default(...)` values.
- Streams: `.snapshots().map((s) => s.docs.map(...).toList())`. Forgetting `.toList()` yields an `Iterable`; forgetting the doc id yields empty ids. Handle `metadata.isFromCache` where offline state matters.

## Collection names and function names

- Collection names come from one constants source (a class of string constants or an enum). With an enum, always use `.name`: passing the enum value where a `String` is expected is a runtime error. Never hardcode collection-name strings in repositories.
- Callable names come from a constants class mirrored from the backend exports. Grouped exports deploy as `group-name` (the dot becomes a dash); verify the deployed name before hardcoding.
- Callables deployed outside the default region must be called through `FirebaseFunctions.instanceFor(region: 'europe-west4')`; the default instance targets `us-central1` and returns `not-found`/`internal` for functions that live elsewhere.

## Error mapping

Every repository catch block does two things: log with the stack trace, and throw a typed domain exception. Never rethrow a raw Firebase exception, never `throw Exception('...')`, never show `e.toString()` to the user.

```dart
// Firestore / Storage: FirebaseException has no details map
on FirebaseException catch (e, stackTrace) {
  debugPrint('Error in getItem: $e\n$stackTrace');
  throw FirebaseHelper.getExceptionFromErrorCode(code: e.code, details: null);
}

// Callables: always pass e.details
on FirebaseFunctionsException catch (e, stackTrace) {
  debugPrint('Error in runJob: $e\n$stackTrace');
  throw FirebaseHelper.getExceptionFromErrorCode(code: e.code, details: e.details);
}
```

How the mapper must work:

1. Check `details['code']` first: backend callables throw `HttpsError(code, message, { code: 'TN_...' })`. `FirebaseFunctionsException` often surfaces as `unknown` or `internal` with the real code buried in `details`, so pass `e.details`, not `e.message`.
2. Fall back to the Firebase code (`permission-denied`, `not-found`, `unauthenticated`, `unavailable`, `deadline-exceeded`, `resource-exhausted`, `invalid-argument`, `already-exists`, and the auth codes).
3. List every spelling of an auth code the SDKs produce across platforms and versions (`user-not-found`, `auth/user-not-found`, `firebase_auth/user-not-found`, `ERROR_USER_NOT_FOUND`).
4. Unknown codes map to a generic unknown exception: that is the "update the mapper" signal.

Traps:

- **Catch the right type.** Firestore and Storage throw `FirebaseException`, not `FirebaseAuthException`; an `on FirebaseAuthException` around a Firestore read never fires. Callables throw `FirebaseFunctionsException`.
- **An auth-only mapper mislabels everything else.** If the default branch returns an auth exception, a Firestore or job failure reaches the user as "user not found". Map non-auth codes to non-auth exceptions (or map Storage/Functions codes by hand in that repository).
- **Context-dependent codes.** `unauthenticated` on the login path may mean "no such user"; on a callable it means an expired session or a failed App Check token. Do not reuse one mapping for both.
- **`permission-denied` usually means a rule or a query that does not mirror its rule** (see `firestore-security-patterns`), not a client bug to retry.
- **App Check.** It is initialised in the flavor entry point; repository code never disables it. A callable returning `unauthenticated` right after a fresh build is most often App Check: check the function logs.

Adding a new backend error code end to end:

1. Backend: add the code to the shared error-code constants and throw it in `HttpsError` details.
2. Client: add the case to the mapper (or the repository's own catch).
3. Domain: add the typed exception.
4. UI: add the case to the exception-to-message translator.
5. Localisation: add the string for every locale in en, nl, then regenerate l10n.

Skip a step and the user gets "something went wrong" for a failure the backend described precisely.

## Protected config

`firebase_options_*.dart` per flavor (none (single emulator build)) and the functions-options file are generated (`flutterfire configure --project=<id> --out=...`) and usually protected by a secrets hook. Regenerate rather than hand-edit; follow the project's override procedure if an edit is truly needed.

## Other converters

- `GeoPoint`: a converter that accepts a `GeoPoint` or a `{latitude, longitude}` map. For proximity search with `findNearest`, store a separate vector field alongside it (`FieldValue.vector([lat, lng])`); see [converters.md](converters.md).
- Uploads: compress images before `putData` and set `contentType` explicitly; see `media-image-handling`.

## Forbidden

- Firebase SDK or this helper outside repositories.
- Manual recursive `Timestamp` walking in a repository.
- `DateTime.parse()` on Firestore data; `DateTime.now()` for server-owned fields.
- `doc.data()!` without an existence check.
- Raw `Exception`, rethrown Firebase exceptions, or `e.toString()` in the UI.
- Catch blocks without the stack trace in the log.
- Hardcoded collection or callable names.

## Testing

- `fake_cloud_firestore` covers repository mapping and queries but does not evaluate security rules.
- Unit-test the converters (Timestamp, String, DateTime, null, garbage input) and the error mapper (details code first, every auth spelling, unknown fallback).
- Silence the expected `debugPrint` in tests that trigger the error path on purpose.
