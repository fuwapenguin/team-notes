# Riverpod templates

Neutral `tasks` feature. Code targets Riverpod 3 with codegen; lines marked `// 2.x` show the
Riverpod 2 difference. Use the repo's own prefixes and constants.

## 1. Repository provider (function, keepAlive)

```dart
part 'firebase_firestore_tasks_repository.g.dart';

class FirebaseFirestoreTasksRepository implements TaskRepository { /* ... */ }

@Riverpod(keepAlive: true)
TaskRepository taskRepository(Ref ref) {
  return FirebaseFirestoreTasksRepository(firestore: FirebaseFirestore.instance);
}
```

- Returns the abstract interface so services depend on the contract and tests can override it.
- Plain `Ref`, never a generated `TaskRepositoryRef`.

## 2. Service provider (function, keepAlive)

```dart
part 'task_service.g.dart';

@Riverpod(keepAlive: true)
TaskService taskService(Ref ref) {
  return TaskService(taskRepository: ref.watch(taskRepositoryProvider));
}
```

The Ref-holding style (`TaskService(ref)` reading `_ref.read(taskRepositoryProvider)` per call) is
also in use; follow the repo.

## 3. Auth streams (keepAlive)

```dart
@Riverpod(keepAlive: true)
Stream<String?> authIdChanges(Ref ref) {
  return ref.watch(authServiceProvider).authIdChanges;
}

@Riverpod(keepAlive: true)
Stream<AppUser?> currentUser(Ref ref) {
  final userId = ref.watch(authIdChangesProvider).value;
  if (userId == null) return Stream.value(null);
  return ref.watch(authServiceProvider).watchUser(userId: userId);
}
```

- `currentUser` rebuilds its stream whenever the auth id changes.
- The stream comes from a service, not from `FirebaseAuth.instance` in the provider.

## 4. Active scope (keepAlive holder) and scope-dependent data

```dart
@Riverpod(keepAlive: true)
class ActiveScope extends _$ActiveScope {
  @override
  String? build() => null;

  void select({required String scopeId}) => state = scopeId;
  void clear() => state = null;
}

@riverpod
Future<List<Task>> tasksForActiveScope(Ref ref) async {
  final scopeId = ref.watch(activeScopeProvider);
  if (scopeId == null) return const [];
  return ref.read(taskServiceProvider).listTasks(scopeId: scopeId);
}
```

Switching scope rebuilds every provider that watches it; those are auto-dispose so old data never
leaks across scopes.

## 5. Action-only controller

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
    if (!ref.mounted) return; // 2.x: if (!_mounted) return;  (flag set in ref.onDispose)
    state = result;
  }
}
```

## 6. Data controller with refresh

```dart
@riverpod
class TaskBoardController extends _$TaskBoardController {
  @override
  FutureOr<TaskBoard> build() {
    return ref.watch(taskServiceProvider).loadBoard();
  }

  Future<void> refresh() async {
    final service = ref.read(taskServiceProvider);
    state = const AsyncLoading();
    final result = await AsyncValue.guard(service.loadBoard);
    if (!ref.mounted) return;
    state = result;
  }
}
```

## 7. Paginated list controller

```dart
@riverpod
class TaskListController extends _$TaskListController {
  Object? _cursor;
  bool _hasMore = true;
  String _query = '';

  bool get hasMore => _hasMore;

  @override
  FutureOr<List<Task>> build() async {
    _cursor = null;
    _hasMore = true;

    final scopeId = ref.watch(activeScopeProvider);
    if (scopeId == null) return const [];

    final page = await ref.read(taskServiceProvider).getTasks(scopeId: scopeId, query: _query);
    _cursor = page.lastDocumentCursor;
    _hasMore = page.hasMore;
    return page.tasks;
  }

  Future<void> loadMore() async {
    if (!_hasMore) return;
    // fetch the next page with _cursor, guard, then append to state
  }

  void setQuery({required String query}) {
    _query = query;
    ref.invalidateSelf();
  }
}
```

Private fields hold non-reactive state; `build()` resets them; `ref.invalidateSelf()` re-runs it.

## 8. Family

```dart
// Function family
@riverpod
Future<Task?> taskById(Ref ref, {required String taskId}) {
  return ref.read(taskServiceProvider).getTask(taskId: taskId);
}

// Notifier family: arguments go on build()
@riverpod
class TaskDetailController extends _$TaskDetailController {
  @override
  FutureOr<Task?> build({required String taskId}) {
    return ref.watch(taskServiceProvider).getTask(taskId: taskId);
  }
}

// Consumer
final taskAsync = ref.watch(taskDetailControllerProvider(taskId: taskId));
```

Arguments need stable equality: strings, ints, enums or Freezed types, never list or map literals.

## 9. Sync notifier

```dart
@riverpod
class TaskFilterController extends _$TaskFilterController {
  @override
  TaskFilter build() => const TaskFilter();

  void setStatus({required TaskStatus status}) {
    state = state.copyWith(status: status);
  }
}
```

## 10. Provider holding a resource

```dart
@riverpod
class TaskVideoController extends _$TaskVideoController {
  @override
  Future<VideoPlayerController> build({required String storagePath}) async {
    final url = await ref.watch(mediaServiceProvider).downloadUrl(path: storagePath);
    final player = VideoPlayerController.networkUrl(Uri.parse(url));
    ref.onDispose(player.dispose); // registered on first init
    await player.initialize();
    return player;
  }
}
```

## 11. Widget consumption

```dart
class TaskListScreen extends ConsumerWidget {
  const TaskListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(authIdChangesProvider, (previous, next) {
      if (next.value == null) context.goNamed(RouteNames.login.name);
    });

    ref.listen(taskListControllerProvider, (previous, next) {
      if (next.hasError && previous?.hasError != true) {
        showErrorSnackBar(context, message: translateException(context, next.error!));
      }
    });

    final tasksAsync = ref.watch(taskListControllerProvider);

    return tasksAsync.when(
      data: (tasks) => TaskList(
        tasks: tasks,
        onLoadMore: () => ref.read(taskListControllerProvider.notifier).loadMore(),
      ),
      loading: () => const AppLoading(),
      error: (error, _) => AppErrorView(
        message: translateException(context, error),
        onRetry: () => ref.invalidate(taskListControllerProvider),
      ),
    );
  }
}
```

- `ref.watch` for state, `ref.read(...notifier)` inside callbacks, `ref.listen` for navigation and
  snackbars.
- All three `AsyncValue` branches handled; the error branch shows a localised message.
- `AppLoading`, `AppErrorView`, `showErrorSnackBar`, `translateException` stand in for the
  project's own components and helpers.

## 12. Tests

```dart
test('rename moves through loading to data', () async {
  final fakeRepo = FakeTaskRepository(seed: [task]);
  final container = ProviderContainer(
    overrides: [taskRepositoryProvider.overrideWithValue(fakeRepo)],
  ); // 3.x alternative: ProviderContainer.test(overrides: [...])
  addTearDown(container.dispose);

  final states = <AsyncValue<void>>[];
  container.listen(taskEditControllerProvider, (_, next) => states.add(next),
      fireImmediately: true);

  await container
      .read(taskEditControllerProvider.notifier)
      .rename(task: task, newTitle: 'New title');

  expect(states, [
    isA<AsyncData<void>>(),
    isA<AsyncLoading<void>>(),
    isA<AsyncData<void>>(),
  ]);
});

testWidgets('list shows seeded tasks', (tester) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [taskRepositoryProvider.overrideWithValue(fakeRepo)],
    child: const MaterialApp(home: TaskListScreen()),
  ));
  // ...
});
```

- Override the repository provider with a fake; that is what repository providers are for.
- Assert the state transition, not only the end state.
- Add a test that disposes the container while the action is in flight to prove the mounted guard.
- More patterns (async errors, `fake_cloud_firestore`): `unit-testing`.
