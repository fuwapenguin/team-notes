# Pagination & search: full examples

Neutral `Item` domain. Adapt names; keep the shape.

## Cursor and page model (data layer)

```dart
// lib/data/services/items/item_cursor.dart
class ItemCursor {
  const ItemCursor._(this.snapshot);
  factory ItemCursor.fromSnapshot(QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
      ItemCursor._(doc);

  final QueryDocumentSnapshot<Map<String, dynamic>> snapshot;
}

class ItemPage {
  const ItemPage({required this.items, required this.cursor, required this.rawCount});

  final List<Item> items;
  final ItemCursor? cursor;   // null on the last page
  final int rawCount;         // docs the query returned, before parsing
}
```

Presentation only passes `ItemCursor` back in; it never reads `snapshot`.

## Repository method

```dart
Future<ItemPage> fetchPage({
  required String tenantId,
  int pageSize = 20,
  ItemCursor? cursor,
  ItemStatus? status,
  String? search,
}) async {
  try {
    Query<Map<String, dynamic>> query = _firestore
        .collection(DatabaseConstants.items)
        .where('tenantId', isEqualTo: tenantId);
    if (status != null) query = query.where('status', isEqualTo: status.name);
    final term = search?.trim().toLowerCase();
    if (term != null && term.isNotEmpty) {
      query = query.where('searchTerms', arrayContains: term);
    }
    query = query
        .orderBy('updatedAt', descending: true)
        .orderBy(FieldPath.documentId, descending: true)
        .limit(pageSize);
    if (cursor != null) query = query.startAfterDocument(cursor.snapshot);

    final snap = await query.get();
    final items = <Item>[];
    for (final doc in snap.docs) {
      try {
        final data = Map<String, dynamic>.from(doc.data());
        data['id'] = doc.id;
        items.add(Item.fromJson(data));
      } catch (e, stackTrace) {
        debugPrint('Skipping malformed item ${doc.id}: $e\n$stackTrace');
        _errorReporter.report(error: e, stack: stackTrace, operation: 'fetchPage.parse');
      }
    }
    final isLastPage = snap.docs.length < pageSize;
    return ItemPage(
      items: items,
      cursor: isLastPage ? null : ItemCursor.fromSnapshot(snap.docs.last),
      rawCount: snap.docs.length,
    );
  } on FirebaseException catch (e, stackTrace) {
    debugPrint('Error in fetchPage: $e\n$stackTrace');
    throw FirebaseHelper.getExceptionFromErrorCode(code: e.code, details: null);
  }
}
```

## Controller (Riverpod 3 `AsyncNotifier`)

```dart
@riverpod
class ItemListController extends _$ItemListController {
  static const _pageSize = 20;
  ItemCursor? _cursor;
  bool _loadingMore = false;
  bool loadMoreFailed = false;

  bool get hasMore => _cursor != null;

  @override
  Future<List<Item>> build({required String tenantId}) async {
    _cursor = null;
    loadMoreFailed = false;
    final page = await ref.read(itemServiceProvider).fetchPage(
          tenantId: tenantId,
          pageSize: _pageSize,
        );
    _cursor = page.cursor;
    return page.items;
  }

  Future<void> loadMore() async {
    if (_loadingMore || _cursor == null || loadMoreFailed) return;
    final current = state.value;
    if (current == null) return;
    _loadingMore = true;
    try {
      final page = await ref.read(itemServiceProvider).fetchPage(
            tenantId: tenantId,
            pageSize: _pageSize,
            cursor: _cursor,
          );
      if (!ref.mounted) return;
      _cursor = page.cursor;
      state = AsyncData([...current, ...page.items]);
    } catch (e, stackTrace) {
      debugPrint('loadMore failed: $e\n$stackTrace');
      if (!ref.mounted) return;
      loadMoreFailed = true;
      state = AsyncData(current); // keep rows; re-emit so the trailing slot shows retry
    } finally {
      _loadingMore = false;
    }
  }

  Future<void> retryLoadMore() async {
    loadMoreFailed = false;
    await loadMore();
  }
}
```

`ref.mounted` is the Riverpod 3 disposal guard; on Riverpod 2 use a `_mounted` flag cleared in
`ref.onDispose`. Verify against the installed version.

## Scroll trigger

```dart
void _onScroll() {
  final position = _scrollController.position;
  if (position.pixels >= position.maxScrollExtent - 200) {
    ref.read(itemListControllerProvider(tenantId: tenantId).notifier).loadMore();
  }
}
```

The controller's lock makes repeated calls harmless.

## `searchTerms` generator (Dart)

```dart
// lib/data/helpers/search_terms.dart
List<String> generateSearchTerms({required List<String> fields, int maxTokens = 300}) {
  final tokens = <String>{};
  void addPrefixes(String text) {
    for (var i = 1; i <= text.length; i++) {
      tokens.add(text.substring(0, i));
    }
  }

  for (final field in fields) {
    final normalised = field.toLowerCase().trim();
    if (normalised.isEmpty) continue;
    tokens.add(normalised);
    addPrefixes(normalised);
    for (final word in normalised.split(RegExp(r'\s+'))) {
      addPrefixes(word);
    }
  }
  return tokens.take(maxTokens).toList();
}

// On every create AND update:
data['searchTerms'] = generateSearchTerms(
  fields: [item.name, item.ownerName, '${item.firstName} ${item.lastName}', item.email],
);
```

## Pagination tests (fake_cloud_firestore)

```dart
test('empty result returns no items and no cursor', () async {
  final page = await repo.fetchPage(tenantId: 't1', pageSize: 2);
  expect(page.items, isEmpty);
  expect(page.cursor, isNull);
});

test('first page returns a cursor, last page does not', () async {
  await seedItems(fake, tenantId: 't1', ids: ['a', 'b', 'c']);
  final first = await repo.fetchPage(tenantId: 't1', pageSize: 2);
  expect(first.items.map((i) => i.id), ['c', 'b']); // assert ids, not just non-empty
  expect(first.cursor, isNotNull);

  final last = await repo.fetchPage(tenantId: 't1', pageSize: 2, cursor: first.cursor);
  expect(last.items.map((i) => i.id), ['a']);
  expect(last.cursor, isNull);
});
```

Remember the fake does not enforce composite indexes or security rules; those need the emulator or
a deployed environment.
