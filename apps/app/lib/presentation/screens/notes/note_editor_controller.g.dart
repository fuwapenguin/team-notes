// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'note_editor_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Its value is what the last action did, so the screen can tell its own delete from a note that vanished.

@ProviderFor(NoteEditorController)
final noteEditorControllerProvider = NoteEditorControllerProvider._();

/// Its value is what the last action did, so the screen can tell its own delete from a note that vanished.
final class NoteEditorControllerProvider
    extends $AsyncNotifierProvider<NoteEditorController, NoteEditorOutcome?> {
  /// Its value is what the last action did, so the screen can tell its own delete from a note that vanished.
  NoteEditorControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'noteEditorControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$noteEditorControllerHash();

  @$internal
  @override
  NoteEditorController create() => NoteEditorController();
}

String _$noteEditorControllerHash() =>
    r'94ef93d9e7da19b6d73355ad1485a19a55145ff4';

/// Its value is what the last action did, so the screen can tell its own delete from a note that vanished.

abstract class _$NoteEditorController
    extends $AsyncNotifier<NoteEditorOutcome?> {
  FutureOr<NoteEditorOutcome?> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<NoteEditorOutcome?>, NoteEditorOutcome?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<NoteEditorOutcome?>, NoteEditorOutcome?>,
              AsyncValue<NoteEditorOutcome?>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
