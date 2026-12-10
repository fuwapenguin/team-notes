import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'unsaved_changes_guard.g.dart';

/// Lets a route's `onExit` ask the open editor whether its unsaved changes may go.
class UnsavedChangesGuard {
  Future<bool> Function()? _mayLeave;

  void register({required Future<bool> Function() mayLeave}) => _mayLeave = mayLeave;

  void unregister({required Future<bool> Function() mayLeave}) {
    if (identical(_mayLeave, mayLeave)) _mayLeave = null;
  }

  /// True when no editor holds the page, or the person chose to discard.
  Future<bool> mayLeave() => _mayLeave?.call() ?? Future.value(true);
}

@Riverpod(keepAlive: true)
UnsavedChangesGuard unsavedChangesGuard(Ref ref) => UnsavedChangesGuard();
