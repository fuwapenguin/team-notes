# Constants reference

Template shapes for a new project. In an existing project, read the real files in
`lib/domain/constants/` and the backend constants folder first; they are the source of
truth, this file is not.

## `DatabaseConstants`

```dart
abstract final class DatabaseConstants {
  // Identity
  static const String usersCollection = 'users';

  // Workspace
  static const String projectsCollection = 'projects';
  static const String projectMembersCollection = 'projectMembers';

  // Project-scoped subcollections (projects/{projectId}/...)
  static const String tasksCollection = 'tasks';
  static const String scheduledJobsCollection = 'scheduledJobs';

  // Shared field names (optional; only if the project uses them in queries)
  static const String fieldCreatedAt = 'createdAt';
  static const String fieldUpdatedAt = 'updatedAt';
  static const String fieldStatus = 'status';
}
```

## `BackendFunctions`

```dart
abstract final class BackendFunctions {
  static const String region = 'europe-west4';

  // Workspace
  static const String createProject = 'createProject';
  static const String addProjectMember = 'addProjectMember';

  // Tasks
  static const String runTask = 'runTask';
  static const String cancelTask = 'cancelTask';
}
```

## `BackendErrors`

```dart
abstract final class BackendErrors {
  // Generic
  static const String validationError = 'APP_VALIDATION_ERROR';
  static const String firestoreWriteError = 'APP_FIRESTORE_WRITE_ERROR';
  static const String unknownInternal = 'APP_UNKNOWN_INTERNAL';

  // Tasks
  static const String taskNotFound = 'APP_TASK_NOT_FOUND';
  static const String taskRunFailed = 'APP_TASK_RUN_FAILED';

  // Standard Firebase codes the mapper handles directly
  static const String unauthenticated = 'unauthenticated';
  static const String permissionDenied = 'permission-denied';
  static const String notFound = 'not-found';
  static const String invalidArgument = 'invalid-argument';

  // Firebase Auth (several spellings per concept across platforms)
  static const String emailAlreadyInUse = 'email-already-in-use';
  static const String emailAlreadyExists = 'auth/email-already-exists';
  static const String emailAlreadyExistsAlt = 'firebase_auth/email-already-exists';
  static const String emailAlreadyInUseLegacy = 'ERROR_EMAIL_ALREADY_IN_USE';
  // ...same alias groups for wrongPassword, userNotFound, userDisabled,
  //    tooManyRequests, invalidEmail
}
```

## `StoragePaths`

```dart
abstract final class StoragePaths {
  static const String _usersFolder = 'users';
  static const String _projectsFolder = 'projects';
  static const String _profilePicturesFolder = 'profile_pictures';
  static const String _tasksFolder = 'tasks';
  static const String _outputsFolder = 'outputs';
  static const String _jpgExtension = '.jpg';

  static String userProfilePicture({required String userId, required String imageId}) =>
      '$_usersFolder/$userId/$_profilePicturesFolder/$imageId$_jpgExtension';

  static String userProfilePicturesFolder({required String userId}) =>
      '$_usersFolder/$userId/$_profilePicturesFolder';

  static String taskOutput({
    required String projectId,
    required String taskId,
    required String fileName,
  }) =>
      '$_projectsFolder/$projectId/$_tasksFolder/$taskId/$_outputsFolder/$fileName';
}
```

| Method | Path |
|---|---|
| `userProfilePicture` | `users/{userId}/profile_pictures/{imageId}.jpg` |
| `taskOutput` | `projects/{projectId}/tasks/{taskId}/outputs/{fileName}` |

Storage folder segments may be snake_case (they are paths, not Firestore fields); keep
whatever `storage.rules` already uses and change both together.

## Drift check

Compare values, not names, between the two sides, e.g. extract every quoted value from
`database_constants.dart` and `firestore_collections.ts` and diff the sorted lists. Any
line on one side only is a bug or an intentional client-only/backend-only constant that
deserves a comment.
