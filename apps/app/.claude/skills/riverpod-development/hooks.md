# Hooks with Riverpod (`flutter_hooks` + `hooks_riverpod`)

Applies only to repos that depend on `hooks_riverpod`. Keep `hooks_riverpod` on the same version
as `flutter_riverpod`.

Hooks own **widget-local** state. Riverpod owns everything shared. They meet as plain values in one
`build()`:

```dart
class TaskFormScreen extends HookConsumerWidget {
  const TaskFormScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formKey = useMemoized(GlobalKey<FormState>.new); // created once, survives rebuilds
    final titleController = useTextEditingController();     // disposed on unmount
    final isExpanded = useState(false);                     // replaces a field + setState

    final user = ref.watch(currentUserProvider);            // Riverpod, unchanged
    ...
  }
}
```

## Which widget

- No local state -> `ConsumerWidget` / `StatelessWidget`.
- Any local state or lifecycle (`TextEditingController`, `FocusNode`, `AnimationController`,
  `Timer`, a toggle, a form key) -> `HookConsumerWidget` / `HookWidget`.
- `StatefulWidget`, `ConsumerStatefulWidget` and `StatefulBuilder` are not used in new
  presentation code. `StatefulBuilder` is a `StatefulWidget` in disguise: extract a private
  `HookWidget` with `useState`.
- If a framework API seems to force a `State` object, restructure first. N dynamic items that need
  N controllers -> one child hook widget per item (one `useAnimationController` each), never hooks
  in a loop. A `State` class that survives needs a written reason.

## Rules

1. **Rules of hooks.** Every `use*()` call is unconditional, in stable order, at the top of
   `build()` or inside another hook. Never in `if`, loops or callbacks: hook slots are positional.
2. **Never mutate a `useState` during build** (it calls `markNeedsBuild` mid-build). Derive a
   local value instead.
3. **Provider writes inside `useEffect` run during build.** Wrap them in
   `WidgetsBinding.instance.addPostFrameCallback`.
4. **Post-await guards.** `context.mounted` replaces `State.mounted`. `useState` notifiers are
   disposed on unmount, so guard writes to them after an await.
5. **Shared hooks** live in `lib/presentation/hooks/`, one file per hook, function name starting
   with `use` (for example `useResendCooldown`).
6. **Boundary.** Ephemeral UI state stays in hooks. Anything shared, surviving navigation, or worth
   a unit test belongs in a controller.
