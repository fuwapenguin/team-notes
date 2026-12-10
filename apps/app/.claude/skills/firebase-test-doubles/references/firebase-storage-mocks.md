---
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://pub.dev/packages/firebase_storage_mocks"
---

# firebase_storage_mocks

An in-memory `FirebaseStorage`. Checked against `firebase_storage_mocks` 0.8.1; confirm the
installed version before relying on an inspection API.

## Hard rules

1. **`MockFirebaseStorage`, never `FirebaseStorage.instance`**, injected through the storage
   repository's constructor the same way production passes the real instance.
2. **Fresh instance in every `setUp`.**
3. **Assert paths against the project's path helper** (e.g. `StoragePaths.*`) if one exists.
   If paths are built inline, assert the **shape** (prefix, owner id, extension, uuid pattern),
   not a hardcoded full string.
4. **Valid image bytes** for anything a widget test will decode: use the shared 1x1 PNG
   (`kTransparentPixelPng`, see `unit-testing` examples). Arbitrary bytes throw
   `Invalid image data`.
5. **`Uint8List` / `XFile`, never `dart:io File`**, in fixtures when the app ships to web.
6. **Every upload-then-write flow gets an orphan-rollback test** (below).

## Wiring

```dart
late MockFirebaseStorage storage;
setUp(() => storage = MockFirebaseStorage());

test('uploadProfilePicture writes under users/<uid>/profile_pictures/', () async {
  final repo = FirebaseStorageRepository(storage: storage);

  final path = await repo.uploadProfilePicture(userId: 'u1', imageData: kTransparentPixelPng);

  expect(path, startsWith('users/u1/profile_pictures/'));
  expect(path, endsWith('.jpg'));
});
```

With a path helper, compare to it:
`expect(path, StoragePaths.userProfilePicture(userId: 'u1', imageId: capturedId));`

## What the mock records (0.8.1)

- `ref()`, `ref(path)`, `child()`, `parent`, `root`, `name`, `fullPath`, `refFromURL`.
- `putData`, `putString`, `putFile`; `getData`; `delete`; `listAll`; metadata get / update.
- `storage.storedDataMap.keys`: uploaded object paths. Keys are normalised without a leading
  slash; `ref.fullPath` also has no leading slash.
- `storage.storedSettableMetadataMap[path]`: the metadata passed on upload.
- `getDownloadURL()` returns a synthetic `https://firebasestorage.googleapis.com/...` URL for a
  stored object and throws `FirebaseException(code: 'object-not-found')` for a missing one.

Older notes may mention `storedFilesMap`; it does not exist in 0.8.x. Check the installed
version's API and assert against what the mock actually recorded.

```dart
expect(
  storage.storedDataMap.keys.single,
  matches(RegExp(r'^items/i1/[0-9a-f-]+\.jpg$')),
);
expect(storage.storedSettableMetadataMap.values.single['contentType'], 'image/jpeg');
```

## The test that earns its keep: orphan rollback

An upload followed by a Firestore write that fails must delete the uploaded object. Otherwise
the object is referenced by nothing, never cleaned up, and (with loose storage rules) possibly
readable by anyone. Write this before any other storage test:

```dart
test('a failed metadata write deletes the uploaded object', () async {
  when(mockItemRepository.updateItem(any)).thenThrow(ItemSaveFailedException());

  final service = ItemService(
    itemRepository: mockItemRepository,
    storageRepository: FirebaseStorageRepository(storage: storage),
  );

  await expectLater(
    service.attachImage(itemId: 'i1', bytes: kTransparentPixelPng),
    throwsA(isA<ItemSaveFailedException>()),
  );

  expect(storage.storedDataMap.keys, isEmpty); // the assertion that matters
});
```

The thrown exception is the setup, not the assertion. A test that only checks `throwsA` passes
just as well against code with no rollback.

## Error branches

Cover the codes a user actually hits, asserting the mapped domain exception type:

- `permission-denied` on upload.
- `object-not-found` on download (the mock throws it for a missing path, so no injection is
  needed).
- The fallback branch for any other code.

If the fallback surfaces `e.message` to the user, that is an untranslated developer string:
assert the type, and report the message leak rather than asserting on it.

The mock has no documented exception-injection hook for uploads. To force an upload failure,
mock the storage repository interface one layer up.

## What it does not emulate

- **Security rules.** Everything is allowed; a green test says nothing about `storage.rules`.
  Rule tests run on the emulator.
- **Real download URLs.** Never assert their format beyond non-empty, never fetch them.
- **Upload progress, resumable uploads, cancellation.**
- **Content-type enforcement and size limits.**

## Never

- Use `dart:io File` in a fixture for a web-shipping app.
- Assert on a synthetic download URL's shape.
- Test an upload without also testing what happens when the step after it fails.
- Hit real Storage from a test.

## Related

`fake-cloud-firestore.md` (the write after the upload), `firebase-auth-mocks.md` (authenticated
uploads); skill `unit-testing` (harness, PNG helper), project media / path-helper skills if installed.
