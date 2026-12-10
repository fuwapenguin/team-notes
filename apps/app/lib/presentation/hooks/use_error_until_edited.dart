import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// The error in [state], hidden once [input] differs from what it was when that error arrived.
Object? useErrorUntilEdited({required AsyncValue<Object?> state, required Object? input}) {
  final shownFor = useRef<AsyncValue<Object?>?>(null);
  final inputAtError = useRef<Object?>(null);
  final edited = useRef(false);
  if (state is! AsyncError) {
    shownFor.value = null;
    return null;
  }
  if (!identical(shownFor.value, state)) {
    shownFor.value = state;
    inputAtError.value = input;
    edited.value = false;
  }
  if (input != inputAtError.value) edited.value = true;
  return edited.value ? null : state.error;
}
