---
name: pagination-search-patterns
description: Firestore cursor pagination and search for Team Notes — opaque typed cursor plus raw count, deterministic ordering with a document-id tie-breaker, tenant scope as the first filter, infinite-scroll locking, streams vs pages, the searchTerms token pattern and the other search options with their costs, composite indexes and the three mandatory pagination tests. Use when adding a paginated list, a search box, a page model, or any query that filters by searchTerms.
---

# Pagination & search

Two canonical shapes: **cursor pagination** with an opaque cursor and a raw document count, and
**denormalised `searchTerms`** for prefix search. Copy them exactly: the composite indexes are built
against the query shape, and the `resilient-list-loading` guarantees depend on it. Full code:
[examples.md](examples.md).

Before adding a list, check what the project does today. If list reads are unbounded collection
reads, or "search" is a client-side filter, say so in the change rather than assuming a pattern
exists.

## Part 1 — Cursor pagination

```dart
Future<ItemPage> fetchPage({
  required String tenantId,
  int pageSize = 20,
  ItemCursor? cursor,
  ItemStatus? status,
}) async {
  Query<Map<String, dynamic>> query = _firestore
      .collection(DatabaseConstants.items)
      .where('tenantId', isEqualTo: tenantId);      // tenant scope FIRST
  if (status != null) query = query.where('status', isEqualTo: status.name);
  query = query
      .orderBy('updatedAt', descending: true)
      .orderBy(FieldPath.documentId, descending: true) // stable tie-breaker
      .limit(pageSize);
  if (cursor != null) query = query.startAfterDocument(cursor.snapshot);
  final snap = await query.get();
  // per-doc parse: see resilient-list-loading
  ...
}
```

Rules:

1. **`startAfterDocument`, never `offset`.** Firestore bills every skipped document, so offset pages
   get linearly more expensive.
2. **Deterministic order.** Order by the sort field, then `FieldPath.documentId` as the last sort.
   Two docs with the same sort value (server timestamps written in one batch) can otherwise appear
   on both pages or neither. `startAfterDocument` without an `orderBy` is forbidden.
3. **Opaque, typed cursor, one class per feature** (`ItemCursor` wrapping the
   `QueryDocumentSnapshot`). It lives in the data layer (`lib/data/services/<feature>/`), never in
   `lib/domain/`. Presentation holds it as a token and never imports `cloud_firestore`. No `dynamic`
   cursors, no raw `DocumentSnapshot` in controller or domain signatures.
4. **Never rebuild a cursor from field values** (`startAfter([doc['updatedAt']])`): it silently
   mis-paginates on ties and breaks when the sort changes.
5. **Return `rawCount`** (docs the query returned). Exhausted when `rawCount < pageSize`; the cursor
   is `null` on the last page. Never derive this from the parsed list length — a skipped malformed
   doc would end pagination early. Returning a non-null cursor on the last page makes the UI fetch
   empty pages forever.
   - When the total is an exact multiple of `pageSize`, this costs one extra empty fetch. To avoid
     it, query `limit(pageSize + 1)`, return the first `pageSize` docs, set `hasMore` from the extra
     doc, and take the cursor from the last **returned** doc, not the extra one.
6. **Named parameters; `pageSize` passed down from the controller** so tests can use a small page.
   Never a hardcoded page size in a widget.
7. **On a Firestore exception:** `debugPrint` (ids and error only), then throw the mapped domain
   exception via the project's Firebase error helper (see `error-handling`).
8. A method that returns the whole (tenant-bounded) set for a special caller, such as an import
   duplicate check, is a separate, explicitly named method, not the paginated one with no limit.

## Tenant scope — the first filter

- The tenant constraint is the first `where` (or the collection path) and **mirrors the security
  rule**. Rules reject queries, they do not filter them: a query the rules cannot prove safe fails
  with `permission-denied` once rules are scoped.
- Path scoping (`tenants/{tenantId}/items`) or field scoping (`where('tenantId', …)`) — follow the
  project's model. The repository takes `required String tenantId`; never a global, never hardcoded.
- A `collectionGroup` query must be constrained to the tenant (an equality `where` the rules also
  enforce, or a path prefix). An unconstrained collection-group or top-level query is a
  cross-tenant leak even if rules happen to deny it today.
- Watch for a scoped-looking method that does not scope: a `userId` parameter that the query never
  uses reads, and bills, the whole collection.

## Infinite scroll

- Trigger `loadMore()` from a `ScrollController` listener near the end (e.g. 200 px before
  `maxScrollExtent`).
- **Lock the trigger**: `if (_loadingPage || _cursor == null) return;`, set the flag, release it in
  `finally`. Without the lock a fast scroll loads page 2 three times; without `finally` one failed
  page leaves the lock set and the list never loads again.
- Disposal guard after the `await` (see `resilient-list-loading`).

## Streams vs pages

A `snapshots()` listener plus `startAfterDocument` gives a live window over one page; new documents
outside it never appear. Pick one per screen:

- **Live, bounded:** `snapshots()` with `limit(n)` for a "latest N" view, no paging.
- **Paged, not live:** `get()` per page, refresh on user action or after a mutation.

Do not build both out of one method. An unbounded live listener on a growing collection is the worst
of both.

## Part 2 — Search

Firestore has no substring or fuzzy search. Options, cheapest first:

| Option | Matches | Cost / limits |
|---|---|---|
| **`searchTerms` token array** + `arrayContains` | prefixes of the whole field and of each word, as-you-type | write-time tokens; uses the query's array-contains clause (limited per query; check the query limitations) |
| **Prefix range** on one normalised field (`>= term`, `< '$term\uf8ff'`) | prefix of that field only ("pan" finds "Pancake", "cake" does not) | the range constrains how the query can be ordered (check the ordering rules for range filters) |
| **Exact normalised field** (`searchName` = lowercased name) + `whereIn` | exact matches, stable case-insensitive ordering, batch lookups (imports) | `whereIn` takes a capped number of values (30 in current docs; check) — chunk the list |
| **Tag arrays** + `arrayContains` / `arrayContainsAny` | category / attribute filters | capped values; array-contains clauses cannot be freely combined (check the query limitations) |
| **A search service** (Algolia, Typesense, vector search) | substring, typo tolerance | a new third-party processor: update the privacy notice and sub-processor list, and say so in the change |
| **Client-side filter** over a loaded list | anything | fine for tens of rows, quietly wrong at hundreds; say explicitly that it is client-side |

Native full-text search via Firestore Pipelines may reach the FlutterFire SDK. Before adopting it,
grep the installed `cloud_firestore` package for the API; never assume it has shipped.

### The `searchTerms` pattern

Add `searchTerms: List<String>` to a searchable document and regenerate it **on every write**
(create and update) from domain fields. Generator in [examples.md](examples.md). Rules:

- **Normalise identically on both sides**: lowercase and trim the tokens and the query input
  (optionally strip diacritics, both sides). A mismatch silently returns nothing.
- **Whole field, its prefixes, and each word's prefixes**, so "mary ann smith" matches "mary ann" and
  "smith".
- **Domain fields only** — nothing the backend could not reproduce.
- **Mirror the generator in the backend** if Cloud Functions write the collection, and keep both in
  lockstep. Changing tokenisation means a backfill of existing documents.
- **Cap the list** (a few hundred tokens). Long fields make the array a write hot spot.
- **Personal data:** `searchTerms` duplicates names and emails. It must be covered by the same
  erasure path as the source fields. Do not index fields nobody searches.
- One shared generator (`lib/data/helpers/`) with a unit test, not one per repository.
- Query: `.where('searchTerms', arrayContains: input.trim().toLowerCase())` after the tenant scope,
  before `orderBy` / `limit` / cursor. Because a query allows only limited array-contains use, a
  search plus a tag filter needs a different design (e.g. equality fields for the filters).

### Filters

Prefer query-side equality filters (each needs its index). Filtering client-side on fetched pages
breaks pagination (a page can come back nearly empty) — acceptable only over a bounded, fully loaded
set. Persisting the user's filter choice across restarts is a product decision; if you do it, keep
it in a dedicated controller.

## Composite indexes

Every `where` + `orderBy` combination (tenant scope + filters + `searchTerms` + order +
tie-breaker) needs an explicit entry in `firestore.indexes.json` (next to `firebase.json`, often the backend
repo root, not `../backend/functions/`); the
automatic single-field indexes do not cover it. Firestore's runtime "missing index" error includes a
creation URL: copy the definition into the JSON, commit it **in the same change as the query**, and
deploy:

```bash
firebase deploy --only firestore:indexes --project <dev project id>   # demo-team-notes
```

Confirm it is `READY` in every environment before relying on it. Merged without the index, the
query fails for every user on first run — and passes every `fake_cloud_firestore` test, because the
fake does not enforce indexes.

## Tests

Minimum for any paginated method: **empty result**, **first page with a cursor**, **last page
without a cursor**. Skipping the last-page case is how an infinite spinner ships. Seed enough docs to
cross the page boundary, and assert on returned document ids, not a non-empty list — a filter that
does nothing still returns rows. For search, test the generator (prefixes, words, normalisation) and
one query that should and one that should not match.

## Forbidden

- `offset(N)` pagination.
- `startAfterDocument` without `orderBy`; ordering without a tie-breaker when the sort field can tie.
- A `dynamic` or raw `QueryDocumentSnapshot` cursor in a service, controller or domain signature;
  a cursor rebuilt from field values.
- Exhaustion from the parsed list length.
- A collection-group or top-level query without a tenant constraint.
- Client-side full-text filtering on a collection that can grow past a few hundred rows.
- A raw substring query against a single field (does not work in Firestore).
- `searchTerms` that are not normalised, or not regenerated on update.
- Hardcoded `pageSize` in a widget.
- A query merged without its composite index.

## Related skills

`resilient-list-loading`, `firestore-security-patterns`, `error-handling`, `firebase-helper`,
`firebase-test-doubles`, `unit-testing`, `privacy-and-compliance`.
