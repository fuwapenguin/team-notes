# Feature walkthrough: tasks

One hypothetical `tasks` feature through every layer. Names are neutral; use the repo's own
prefixes, folder style and constants class when you apply it.

## 1. Domain: entity

`lib/domain/tasks/task.dart`

```dart
@freezed
sealed class Task with _$Task {
  @JsonSerializable(explicitToJson: true)
  const factory Task({
    required String id,
    required String title,
    required String ownerId,
    @Default(<String>[]) List<String> assigneeIds,
    String? notes,
    @TimestampConverter() required DateTime dateCreated,
    @TimestampConverter() required DateTime dateModified,
  }) = _Task;

  const Task._();

  factory Task.fromJson(Map<String, dynamic> json) => _$TaskFromJson(json);
}
```

- No Firebase import. `DateTime` fields that round-trip through Firestore use the repo's timestamp
  converter.
- `explicitToJson: true` whenever the entity nests another Freezed class. See `freezed-models`.

## 2. Domain: repository interface

`lib/domain/tasks/task_repository.dart`

```dart
class PaginatedTasks {
  const PaginatedTasks({required this.tasks, required this.hasMore, this.lastDocumentCursor});
  final List<Task> tasks;
  final bool hasMore;
  final Object? lastDocumentCursor;
}

abstract class TaskRepository {
  Future<PaginatedTasks> getTasks({
    required String ownerId,
    Object? lastDocumentCursor,
    int? pageSize,
  });
  Future<Task?> getTask({required String taskId});
  Future<void> createTask({required Task task});
  Future<void> updateTask({required Task task});
  Future<void> deleteTask({required String taskId});
  Stream<Task?> watchTask({required String taskId});
  Future<void> requestSummary({required String taskId});
}
```

- Abstract class, named parameters everywhere.
- `PaginatedTasks` is a plain helper type; Freezed is only needed for serialisation or `copyWith`.

## 3. Data: repository implementations

`lib/data/repositories/firebase_firestore/firebase_firestore_tasks_repository.dart`

```dart
part 'firebase_firestore_tasks_repository.g.dart';

class FirebaseFirestoreTasksRepository implements TaskRepository {
  FirebaseFirestoreTasksRepository({required FirebaseFirestore firestore})
      : _firestore = firestore;

  final FirebaseFirestore _firestore;
  static const String _collectionPath = DatabaseConstants.tasksCollection;

  @override
  Future<Task?> getTask({required String taskId}) async {
    try {
      final doc = await _firestore.collection(_collectionPath).doc(taskId).get();
      if (!doc.exists) return null;
      return Task.fromJson(doc.data()!);
    } on FirebaseException catch (e, stackTrace) {
      debugPrint('Error in getTask: $e\n$stackTrace');
      throw FirebaseHelper.getExceptionFromErrorCode(code: e.code, details: e.message);
    }
  }

  // ... remaining methods follow the same shape
}

@Riverpod(keepAlive: true)
TaskRepository taskRepository(Ref ref) {
  return FirebaseFirestoreTasksRepository(firestore: FirebaseFirestore.instance);
}
```

A Cloud Functions source gets its own repository; it does not share one with Firestore.

`lib/data/repositories/firebase_functions/firebase_functions_tasks_repository.dart`

```dart
@override
Future<void> requestSummary({required String taskId}) async {
  try {
    await _functions
        .httpsCallable(BackendFunctions.summarizeTask)
        .call(<String, dynamic>{'taskId': taskId});
  } on FirebaseFunctionsException catch (e, stackTrace) {
    debugPrint('Error in requestSummary: $e\n$stackTrace');
    throw FirebaseHelper.getExceptionFromErrorCode(code: e.code, details: e.details);
  }
}
```

- `implements` the domain interface; the provider returns the interface type.
- Collection and function names come from constants, never string literals.
- The `on` clause names the exception type the SDK actually throws for that call.
- `keepAlive: true`: a repository is a stable dependency (see `riverpod-development`).

## 4. Data: service

`lib/data/services/tasks/task_service.dart`

```dart
part 'task_service.g.dart';

class TaskService {
  TaskService({required TaskRepository taskRepository}) : _taskRepository = taskRepository;

  final TaskRepository _taskRepository;

  Future<Task?> getTask({required String taskId}) => _taskRepository.getTask(taskId: taskId);

  Future<void> renameTask({required Task task, required String newTitle}) async {
    if (newTitle.trim().isEmpty) throw const TaskTitleEmptyException();
    await _taskRepository.updateTask(task: task.copyWith(title: newTitle.trim()));
  }
}

@Riverpod(keepAlive: true)
TaskService taskService(Ref ref) {
  return TaskService(taskRepository: ref.watch(taskRepositoryProvider));
}
```

- The business rule (title must not be empty) sits here, testable with a fake repository.
- If the repo uses the Ref-holding style (`TaskService(this._ref)` reading
  `_ref.read(taskRepositoryProvider)` per call), follow it there.

## 5. Presentation: controller (co-located)

`lib/presentation/screens/tasks/edit/task_edit_controller.dart`

```dart
part 'task_edit_controller.g.dart';

@riverpod
class TaskEditController extends _$TaskEditController {
  @override
  FutureOr<void> build() {}

  Future<void> rename({required Task task, required String newTitle}) async {
    final service = ref.read(taskServiceProvider);
    state = const AsyncLoading();
    final result = await AsyncValue.guard(
      () => service.renameTask(task: task, newTitle: newTitle),
    );
    if (!ref.mounted) return; // Riverpod 3; on 2.x use the _mounted flag
    state = result;
  }
}
```

- Calls the **service**, never the repository.
- Dependencies captured before the first await; `AsyncValue.guard`; guard, then write. See
  `riverpod-development`.

## 6. Presentation: screen

`lib/presentation/screens/tasks/edit/task_edit_screen.dart`

```dart
class TaskEditScreen extends ConsumerWidget {
  const TaskEditScreen({super.key, required this.task});
  final Task task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(taskEditControllerProvider, (previous, next) {
      if (next.hasError && previous?.hasError != true) {
        showErrorSnackBar(context, message: translateException(context, next.error!));
      }
    });

    final isLoading = ref.watch(taskEditControllerProvider).isLoading;

    return AppScaffold(
      title: context.loc.taskEditTitle,
      body: AppButton(
        label: context.loc.save,
        loading: isLoading,
        onPressed: () => ref
            .read(taskEditControllerProvider.notifier)
            .rename(task: task, newTitle: /* field value */ ''),
      ),
    );
  }
}
```

- `ref.watch` for state, `ref.read(...notifier)` for actions, `ref.listen` for side effects.
- The screen never touches `TaskService` or `TaskRepository`.
- Use the project's own UI components and its exception-translation helper; `AppScaffold`,
  `AppButton`, `showErrorSnackBar` and `translateException` stand in for them here.
- In a repo that uses `flutter_hooks`, a screen with local state (text controllers, form key) is a
  `HookConsumerWidget`; see `riverpod-development`.
