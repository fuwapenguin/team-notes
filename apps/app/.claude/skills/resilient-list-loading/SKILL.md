---
name: resilient-list-loading
description: Loading contract for long or paginated Firestore list screens in Team Notes — per-document parsing, raw-count exhaustion, best-effort count(), loading-not-empty while the tenant id resolves, loadMore with re-entrancy guard and retry, distinct loading/empty/error states, tenant teardown and composite indexes. Use when a list spins forever or renders empty despite data, or when building any paginated controller, screen, count or loadMore.
---

# Resilient list loading

End-to-end contract for any screen that loads a long or paginated Firestore list. The query shape
(cursor, filters, `searchTerms`) lives in `pagination-search-patterns`; read both together.

"Tenant" below means whatever scopes the data in this project (a business, company, project,
school…). Pick one list screen that meets every box as the project's reference implementation and
name it here; copy its shape for new lists.

## Why list screens break (the three failure modes)

1. **A non-critical `count()` aggregation kills the list.** Aggregations can fail transiently. If
   the count runs in the same `Future.wait` as the page query, its failure fails the whole screen
   even though the list loaded.
2. **One malformed document throws the whole page.**
   `.docs.map((d) => Model.fromJson(d.data())).toList()` throws if any one doc fails to parse
   (missing required field, unknown enum value, null in a non-nullable timestamp converter), so one
   bad row hides every row.
3. **A throwing provider can become a perpetual spinner.** Riverpod 3 retries a failing provider
   automatically, so a throw in an `AsyncNotifier.build()` shows as endless loading instead of an
   error. Never let a non-critical dependency throw in `build()`. (Check the retry behaviour of the
   installed Riverpod version.)

## The contract (every box, every list screen)

- [ ] The repository parses each doc in isolation; a bad doc is skipped and reported (id only), not fatal.
- [ ] Exhaustion and the cursor derive from the **raw** docs (`rawCount`, `docs.last`), never the parsed count.
- [ ] Any total `count()` is best-effort: its failure never fails the list, and an unknown count is hidden, never shown as `0`.
- [ ] The controller awaits its tenant id, so a resolving dependency renders **loading**, not an empty list.
- [ ] `loadMore` has a re-entrancy guard; a failed page keeps existing rows and offers retry.
- [ ] The error state is localized and retryable — never `Text(error.toString())`.
- [ ] Loading, empty and error states all exist and are distinct.
- [ ] Switching tenant tears the list down (auto-dispose, parameterised by the tenant id).
- [ ] Composite indexes for every sort/filter combination are in `firestore.indexes.json` (next to `firebase.json`, often the backend repo root, not `../backend/functions/`) and deployed.

## Layer 1 — Repository: parse each doc in isolation

```dart
final snap = await query.get();
final items = <Item>[];
for (final doc in snap.docs) {
  try {
    final data = Map<String, dynamic>.from(doc.data());
    data['id'] = doc.id;
    items.add(Item.fromJson(data));
  } catch (e, stackTrace) {
    debugPrint('Skipping malformed item ${doc.id}: $e\n$stackTrace');
    _errorReporter.report(error: e, stack: stackTrace, operation: 'getItems.parse');
  }
}
return ItemPage(
  items: items,
  cursor: snap.docs.isEmpty ? null : ItemCursor.fromSnapshot(snap.docs.last),
  rawCount: snap.docs.length,
);
```

- `rawCount` and the cursor track the raw docs, so skipping a bad doc cannot end pagination early or
  strand later rows.
- Report skipped docs through the injected error-reporting service (see `error-handling`), not only
  `debugPrint`. If the project has no reporter yet, add it there when it lands.
- Log the doc id and the error only, never field values (they may be personal data). **If the doc id
  is itself a secret** (an invitation token as id), do not log it at all — log a dropped-row count.
- **Skipping is invisible to the user — a tradeoff, not a free win.** Where a missing row has real
  consequences (a record carrying a safety flag, a record that must stay auditable), also show a
  non-blocking "N items could not be displayed" hint. The real fix is correcting the bad document or
  the model drift, never permanent skipping.
- Recurring per-doc parse code belongs in one shared resilient-page-parse helper once a second
  repository needs it.

## Layer 2 — Controller (`AsyncNotifier`)

### Exhaustion from the raw count

`exhausted: page.rawCount < pageSize` (equivalently `hasMore: rawCount == pageSize`). Never
`items.length < pageSize`.

### Count is best-effort

Never `Future.wait([listQuery, countQuery])`. Fetch the count separately (concurrently is fine),
catch its failure, and expose whether it is known:

```dart
Future<int?> _fetchCountOrNull() async {
  try {
    return await _service.countItems(tenantId: tenantId, filter: _filter);
  } catch (e, stackTrace) {
    debugPrint('Non-fatal: count failed, list still rendered: $e\n$stackTrace');
    return null;
  }
}

bool get totalCountKnown => _totalCount != null;
```

The screen hides the count header when the count is unknown. Never show a wrong `0`.

### Await the tenant id — loading, not empty

Returning `AsyncData([])` while the tenant id is still resolving shows an empty state to a user who
has data. Await the dependency so loading stays loading, and so `build()` re-runs when the tenant
changes:

```dart
final tenantId = await ref.watch(activeTenantIdProvider.future);
if (tenantId == null) return const []; // genuinely no tenant
```

If the tenant-id provider is synchronous and nullable, `null` is ambiguous (loading vs none).
Disambiguate on its async source (for example the current-user provider's `.future`), or
parameterise the controller by `tenantId` and let the screen null-guard before building it, or
return `Stream.empty()` from a stream provider while auth resolves so the consumer stays in
`loading`.

### `loadMore` must not wipe rows

- A re-entrancy guard (`_loadingMore`) so a fast scroll does not fire the same page three times,
  released in `finally`.
- Keep the last good cursor so a failed page can be retried from the same place.
- The disposal guard after every `await` (`if (!ref.mounted) return;` in Riverpod 3; a manual
  `_mounted` flag set in `ref.onDispose` in Riverpod 2).
- A memory cap on accumulated rows for very long lists.
- **A failed next page never replaces `state` with `AsyncError`.** Keep the rows, set a
  `loadMoreFailed` flag, re-emit state so the trailing slot rebuilds, and expose `retryLoadMore()`
  that clears the flag and re-fetches. Suppress scroll-triggered auto-retry while failed so it
  cannot hammer the backend.

### keepAlive is a tradeoff, not a default

- **Tenant-scoped list controllers stay auto-dispose** and are parameterised by the tenant id, so a
  tenant switch tears them down. A list kept alive across a tenant switch is a tenant-leak bug.
- Within one tenant, add keepAlive only when re-entry speed genuinely matters **and** every mutation
  refreshes the list (create / edit / import call `refresh()`; delete updates state locally). A
  write path that does not refresh makes a kept-alive list silently stale, and a kept-alive list
  does not see other devices' writes until something invalidates it.
- Prefer `@Riverpod(keepAlive: true)` so the intent is visible in the generated type; `ref.keepAlive()`
  inside `build()` is for conditional keep-alive.

## Layer 3 — Screen

`asyncValue.when(...)` renders three distinct states:

- `loading:` a layout-matched skeleton for long lists (see `animations`), never a blank. If the
  project has no skeleton widget yet, the first list that needs one creates it in
  `lib/presentation/widgets/loading/` and documents it in `ui-components`.
- `data:` empty → a localized empty state; non-empty → the list plus a trailing slot: a small
  loading indicator while loading more, a retry tile when `loadMoreFailed`.
- `error:` a localized, **retryable** widget: icon, `context.loc` message, a retry button calling
  `ref.invalidate(<listProvider>)`. Map exceptions to messages via `error-handling`. Never
  `Text(error.toString())`.

**A derived model hides the loading state.** A controller that folds a list in with
`ref.watch(listProvider).value ?? const []` turns "still loading" and "failed" into "none". Any
widget that shows an empty state from such a derived model must also watch the source `AsyncValue`
and render its loading / retryable error first.

New copy (`<feature>LoadError`, `<feature>LoadMoreError`, `<feature>Empty`) goes into every ARB file
(see `localization`); reuse the shared `retry` / `loadMore` keys.

## Composite indexes

Every sort/filter combination the paginated query can issue needs an entry in
`firestore.indexes.json`, deployed and `READY` in every environment (demo-team-notes and
none). A missing or still-building index throws like any other query failure, which
lands in the error state. Verify the index list in each environment before relying on a new
combination (see `pagination-search-patterns`).

## Migrating an old list

Lists still using `.docs.map(fromJson).toList()` or a count inside `Future.wait` are migration
targets. Bring one list fully up to this contract at a time; keep a short list of remaining targets
in the project docs.

## Forbidden

- `Future.wait([listQuery, countQuery])`.
- `.docs.map((d) => Model.fromJson(...)).toList()` on a multi-doc page.
- Exhaustion from the parsed list length.
- `AsyncData([])` while the tenant id or another dependency is still loading.
- An empty state shown from `.value ?? const []` without checking the source provider first.
- `Text(error.toString())` in an `error:` branch.
- A failed `loadMore` that replaces `state` with `AsyncError` and erases loaded rows, or an infinite
  load-more spinner with no retry.
- A count shown as `0` when the count query failed.
- A kept-alive tenant-scoped list.

## Related skills

`pagination-search-patterns`, `error-handling`, `riverpod-development`, `localization`,
`ui-components`, `animations`, `privacy-and-compliance`.
