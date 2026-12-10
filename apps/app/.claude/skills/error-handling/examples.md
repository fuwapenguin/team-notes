# Error handling examples

Neutral templates. Replace `your_app` with the package name and check real helper names
(mapper, snack bar, reporter provider) before copying.

## 1. Repository calling a Cloud Function

```dart
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:your_app/data/helpers/error_mapper.dart';
import 'package:your_app/domain/constants/backend_functions.dart';
import 'package:your_app/domain/exceptions/task_exceptions.dart';

class FunctionsTaskRepository implements TaskRepository {
  FunctionsTaskRepository({required FirebaseFunctions functions})
      : _functions = functions;

  final FirebaseFunctions _functions;

  @override
  Future<String> runTask({required String taskId}) async {
    try {
      final result = await _functions
          .httpsCallable(BackendFunctions.runTask)
          .call<Map<String, dynamic>>({'taskId': taskId});
      return result.data['runId'] as String;
    } on FirebaseFunctionsException catch (e, stackTrace) {
      debugPrint('Error in runTask: $e\n$stackTrace');
      throw ErrorMapper.fromCode(code: e.code, details: e.details);
    } catch (e, stackTrace) {
      debugPrint('Error in runTask: $e\n$stackTrace');
      throw TaskRunFailedException(e);
    }
  }
}
```

## 2. Repository reading Firestore

```dart
@override
Future<Task?> getTask({required String taskId}) async {
  try {
    final doc = await _firestore
        .collection(DatabaseConstants.tasksCollection)
        .doc(taskId)
        .get();
    if (!doc.exists) return null; // expected absence, not an error
    return Task.fromJson({...doc.data()!, 'id': doc.id});
  } on FirebaseException catch (e, stackTrace) {
    debugPrint('Error in getTask: $e\n$stackTrace');
    throw ErrorMapper.fromCode(code: e.code, details: null);
  } catch (e, stackTrace) {
    // Typically a deserialization failure: schema drift, worth reporting.
    debugPrint('Error in getTask: $e\n$stackTrace');
    throw TaskFetchException(e);
  }
}
```

- Firestore throws `FirebaseException` with codes like `permission-denied`; no details map.
- `on FirebaseAuthException` here would never fire.

## 3. Repository that throws its own domain exception inside the try

```dart
try {
  final doc = await _firestore.collection(DatabaseConstants.tasksCollection).doc(id).get();
  if (!doc.exists) throw TaskNotFoundException(taskId: id);
  return Task.fromJson({...doc.data()!, 'id': doc.id});
} on TaskException {
  rethrow; // do not re-wrap our own typed error
} on FirebaseException catch (e, stackTrace) {
  debugPrint('Error in getTaskOrThrow: $e\n$stackTrace');
  throw ErrorMapper.fromCode(code: e.code, details: null);
}
```

## 4. Retryable vs real failure via `originalException`

```dart
String localizeTaskRunError(AppLocalizations loc, TaskRunFailedException error) {
  final original = error.originalException;
  if (original is FirebaseFunctionsException) {
    final details = original.details;
    if (details is Map &&
        (details['code'] == BackendErrors.aiOverloaded ||
            original.code == 'unavailable')) {
      return loc.errorTryAgainShortly;
    }
  }
  return loc.errorTaskRunFailed;
}
```

## 5. Controller with `AsyncValue.guard`

```dart
@riverpod
class TaskDetailController extends _$TaskDetailController {
  @override
  Future<Task?> build({required String taskId}) =>
      ref.read(taskServiceProvider).getTask(taskId: taskId); // no try/catch in build

  Future<void> rename(String newTitle) async {
    final current = state.value;
    if (current == null) return;
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() async {
      await ref.read(taskServiceProvider).update(current.copyWith(title: newTitle));
      return ref.read(taskServiceProvider).getTask(taskId: current.id);
    });
    if (!ref.mounted) return;
    state = result;
  }
}
```

## 6. Terminal catch with reporting

```dart
Future<void> deleteTask(String taskId) async {
  final errorReporter = ref.read(errorReporterProvider); // before the first await
  state = const AsyncLoading();
  try {
    await ref.read(taskServiceProvider).delete(taskId);
    if (!ref.mounted) return;
    state = const AsyncData(null);
  } catch (e, st) {
    unawaited(errorReporter.report(e, st, severity: ErrorSeverity.error));
    if (!ref.mounted) return;
    state = AsyncError(e, st);
  }
}
```

## 7. Widget rendering all states

```dart
final taskAsync = ref.watch(taskDetailControllerProvider(taskId: taskId));

return taskAsync.when(
  data: (task) => task == null ? const TaskEmptyView() : TaskView(task: task),
  loading: () => const AppLoading(),
  error: (error, _) => AppErrorView(
    message: localizeError(context.loc, error),
    onRetry: () => ref.invalidate(taskDetailControllerProvider(taskId: taskId)),
  ),
);
```

## 8. Logging without PII

```dart
// Right
debugPrint('Error in addContact: $e\n$stackTrace');

// Wrong: name and email end up in logs and breadcrumbs
debugPrint('Error adding contact $name <$email>: $e');
```

