---
name: constants-management
description: Identifier discipline for Team Notes — every Firestore collection name, Cloud Function name, backend error code, storage path, asset path and region resolves through one named constant, and collection names and error codes are mirrored line-for-line between the client and the backend. Use when adding or renaming a collection, callable, error code, storage path or asset, or when you are about to type an identifier string.
---

# Constants management

**No magic strings for identifiers.** Collection names, Cloud Function names, error
codes, storage paths, asset paths and the functions region each live in exactly one
constants file per side. Code references the constant, never the literal.

Constants drift is the most common cross-stack bug, and it is silent: Firestore does not
say a collection does not exist, it returns an empty stream and the UI shows a permanent
empty state. An error code that exists on one side only degrades to a generic message.

Read the existing constants files before adding anything. The codebase wins on file
names and naming style; this skill wins on the rules.

## The mirror (critical)

| Concept | Client (Dart) | Backend (TS/JS) |
|---|---|---|
| Collection names | `DatabaseConstants` | `COLLECTIONS` (`firestore_collections.ts`) |
| Error codes | `BackendErrors` | `ERROR_CODES` (`<prefix>_error_codes.ts`) |
| Callable names | `BackendFunctions` | the exported function names |
| Functions region | `BackendFunctions.region` | region constant / `setGlobalOptions` |

- **Values match exactly.** If the backend writes `COLLECTIONS.TASK_RUNS = "taskRuns"`,
  the client reads `DatabaseConstants.taskRunsCollection = 'taskRuns'`.
- **Both sides in the same change** (same commit or PR). Never one side "for now".
- A backend that is shared with other apps may hold collections that are not yours. They
  do not go in your constants file and your code never touches them.

## Naming

| Kind | Name | Value |
|---|---|---|
| Collection (Dart) | `<name>Collection` | camelCase, e.g. `'taskRuns'` |
| Collection (TS) | `UPPER_SNAKE` key | same camelCase value |
| Callable | camelCase = exported function name | `'runTask'` |
| Error code (Dart) | camelCase | `'<PREFIX>_UPPER_SNAKE'`, e.g. `taskNotFound = 'APP_TASK_NOT_FOUND'` |
| Error code (TS) | `<PREFIX>_UPPER_SNAKE` key | same value |
| Asset | descriptive camelCase | `logoMark` |
| Storage path builder | `<subject><Kind>` method | `projectLogo(...)` |

- Collection and field names are camelCase, never snake_case, to match Dart field names.
- Custom error codes carry one short project prefix so they never clash with Firebase's
  own codes. If the project already uses another format, keep it consistent.
- Class names stay vendor-neutral so the backend can change without renaming callers:
  `DatabaseConstants` (not `FirestoreConstants`), `BackendFunctions` (not
  `CloudFunctionsConstants`), `BackendErrors` (not `FirebaseErrors`).

## Forbidden

- Literal collection names: `_firestore.collection('tasks')`.
- Literal callable names: `httpsCallable('runTask')`.
- Literal error codes in a mapper or comparison: `case 'APP_TASK_NOT_FOUND':`,
  `e.details['code'] == 'X'`, `throw new HttpsError("not-found", "X")` with the code as a
  literal.
- Inline storage paths: `'projects/$id/logo.png'`.
- Raw asset paths in widgets: `Image.asset('assets/icons/foo.png')`.
- A hardcoded region string outside the region constant.
- The same constant defined in two files on one side.
- A different value for the same concept on the two sides.

## Adding one

1. Add the constant on the side that owns it, in the right feature group.
2. Collection or error code: add the mirror on the other side in the same change.
3. New collection: add security-rule coverage (`firestore-security-patterns`) and any
   indexes it needs.
4. New error code: exception class + mapper case + localized strings
   (`error-handling` skill).
5. New storage path: update `storage.rules` to the same path shape.
6. Grep for existing hardcoded occurrences of the value and replace them.

## Renaming a collection or code

A rename is a data change, not a refactor:
1. Client constant value.
2. Backend constant value.
3. `firestore.rules` match path.
4. `firestore.indexes.json` entries.
5. Data migration of the existing documents. This can cost money: ask the owner first.

## Flutter

All files in `lib/domain/constants/`:

| File | Class | Holds |
|---|---|---|
| `database_constants.dart` | `DatabaseConstants` | Collection names (optionally shared field names) |
| `backend_functions.dart` | `BackendFunctions` | Callable names + `region` |
| `backend_errors.dart` | `BackendErrors` | Backend error codes + Firebase Auth code aliases |
| `storage_paths.dart` | `StoragePaths` | Storage path builders |
| `<prefix>_assets.dart` | `<Prefix>Assets` | Asset paths |

```dart
abstract final class DatabaseConstants {
  // Tasks
  static const String tasksCollection = 'tasks';
  static const String taskRunsCollection = 'taskRuns'; // subcollection of tasks/{id}
}

abstract final class BackendFunctions {
  static const String region = 'europe-west4'; // the project's region
  static const String runTask = 'runTask';
}
```

- Make the classes non-instantiable (`abstract final class`, or a private `X._()`
  constructor).
- Group with a short feature comment (`// Tasks`, `// Billing`).
- Subcollection constants hold the leaf name only; the repository composes the path.
- Some codebases use an enum (`FirestoreCollections.tasks.name`); follow it if present,
  but do not mix an enum and a constants class.
- Callables: `FirebaseFunctions.instanceFor(region: BackendFunctions.region)
  .httpsCallable(BackendFunctions.runTask)`.
- `BackendErrors` also holds every alias of each Firebase Auth code
  (`email-already-in-use`, `auth/email-already-exists`, `firebase_auth/...`,
  `ERROR_...`); add all aliases for a new Auth code.

### Storage paths

```dart
abstract final class StoragePaths {
  static const String _projectsFolder = 'projects';
  static const String _brandFolder = 'brand';
  static const String _pngExtension = '.png';

  static String projectLogo({required String projectId, required String imageId}) =>
      '$_projectsFolder/$projectId/$_brandFolder/$imageId$_pngExtension';

  static String projectBrandFolder({required String projectId}) =>
      '$_projectsFolder/$projectId/$_brandFolder';
}
```

- Private segment constants keep raw strings greppable but hidden from callers; reuse
  them, add new ones only for new segments.
- Builders take named `required` parameters.
- Only the storage repository calls `StoragePaths`; widgets, services and controllers
  never build paths.
- `storage.rules` mirrors the folders segment by segment.

### Assets

```dart
abstract final class AppAssets {
  static const String _images = 'assets/images';
  static const String _logos = 'assets/logos';

  static const String emptyState = '$_images/empty_state.png';
  static const String logoMark = '$_logos/logo_mark.svg';
}
```

Add the file under `assets/`, make sure `pubspec.yaml` lists the directory under
`flutter.assets`, then add the constant. Use `Image.asset(AppAssets.x)` /
`SvgPicture.asset(AppAssets.x)`.

### Catalogs next to their model

A value set tightly coupled to one entity (e.g. activity-log action types the entity
parses) may live next to that model instead of in `constants/`. When the backend
produces values the client consumes, make the client side an **open** enum with a
static `tryParse(String?)` (an unknown value from a newer backend must not make
`fromJson` throw), and the backend side a strict `as const` object with a derived union
type so the compiler rejects unregistered values. Register a new value in both files plus
its localized label in every locale.

## Checklist

- [ ] No raw identifier string in client or backend code.
- [ ] Collection / error-code change applied to both sides with identical values.
- [ ] New collection has rules (and indexes); new storage path has storage rules.
- [ ] New error code wired through the `error-handling` chain.
- [ ] Rename: rules, indexes and a data migration planned, with approval for any paid step.

## More

- Full example files for both sides: [reference.md](reference.md)
- Related skills: `error-handling`, `firestore-security-patterns`, `firebase-gcp`.
