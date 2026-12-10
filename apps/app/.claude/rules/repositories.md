---
paths:
  - "lib/data/repositories/**"
  - "lib/data/services/**"
  - "lib/data/helpers/**"
  - "lib/domain/repositories/**"
  - "lib/domain/repository_interfaces/**"
---

# Data layer: must-read rules

Repositories are the only files allowed to touch a Firebase SDK. Services orchestrate
repositories and hold the business decisions; controllers call services. Detail: the
`firebase-helper`, `error-handling`, `constants-management`, `freezed-models`,
`pagination-search-patterns`, `resilient-list-loading` and `media-image-handling` skills.

## Shape
- Repositories and services are `@Riverpod(keepAlive: true)` with a plain `Ref`; they hold no
  screen state. Controllers are auto-dispose unless you can name the reason.
- Every concrete repository implements a domain interface that uses Dart/domain types only. Never
  return `DocumentSnapshot`, `QuerySnapshot` or any Firestore type above the repository; a page
  cursor is an opaque typed wrapper per feature.
- Every method takes named `{required Type name}` parameters. Only framework overrides and
  `fromJson` stay positional.
- No business logic in a repository: it maps documents to entities and back, nothing more.

## Firestore instance
Constructors take `{required FirebaseFirestore firestore}`: no nullable param, no
`?? FirebaseFirestore.instance` fallback. The provider passes `ref.watch(firebaseFirestoreProvider)`.
With a named database, `FirebaseFirestore.instance` silently reads the empty `(default)` one and
the failure looks like a rules denial. Every new Firestore repository gets a regression test that
builds it through its provider with `firebaseFirestoreProvider` overridden by a fake and
round-trips a seeded doc.

## Errors
```dart
on FirebaseException catch (e, stackTrace) {
  debugPrint('Error in <Class>.<method>: $e\n$stackTrace');
  _errorReporter.maybeReportFirebase(cause: e, stack: stackTrace, operation: '<method>');
  throw FirebaseHelper.getExceptionFromErrorCode(code: e.code, details: null);
}
```
- Cloud Functions: catch `FirebaseFunctionsException` and pass `e.details`.
- If the project has an error reporter, inject it with a no-op default; reporting never replaces
  the typed throw.
- Findings, not preferences: `catch (e) {}` or `return null` swallows; `throw Exception('...')`
  (untyped, unmappable); a new domain exception without its translation case and EN+NL strings.
- Logs carry IDs and the error only: no names, emails, phones, tokens or generated content. When a
  doc ID is itself a credential (invite token), log a count instead.

## Constants, never literals
Collections, callable names (+ region), storage paths, backend error codes: the project's
constants classes (`DatabaseConstants`/`FirestoreCollections`, `BackendFunctions`/`CloudFunctions`,
`StoragePaths`, `BackendErrors`). A missing constants class is created in the same change that
needs it, migrating the existing literals.

## Dates
Every Freezed `DateTime` field carries `@TimestampConverter()` / `@NullableTimestampConverter()`, so
reads are a straight `fromJson(doc.data()!)`. A runtime `convertTimestamps` call or inline
`toDate()` is legacy: add the annotation and remove the call. Writes use
`FieldValue.serverTimestamp()` for created/updated fields, never `DateTime.now()`.

## Queries
- Tenant/owner ids are `required` params passed down from the controller, never read from a
  global or provider inside the repository.
- Rules are not filters: the query carries the same scoping as the rule (owner/tenant `where`
  first), or it fails at runtime.
- Multi-doc reads parse each doc in its own `try/catch`, skip and report the bad one, and derive
  `hasMore`/cursor from the raw `docs.length`/`docs.last`, never the parsed list.
- Pagination: cursor (`startAfterDocument`) with a deterministic `orderBy` + doc-id tie-breaker.
  Never `offset()`. Search uses a denormalised lowercase `searchTerms` array, not client-side
  filtering of growing collections.
- Every new `where` + `orderBy` combination gets a composite index in `firestore.indexes.json`.
- If the model has an `id` mirroring the doc id: merge it on read, remove it on write.

## Streams and uploads
- A repository returns the `snapshots()` stream and never subscribes to it itself; the consumer
  cancels on dispose.
- Upload-then-write: if the Firestore write or callable after a Storage upload fails, delete the
  uploaded object in the catch, then rethrow.
