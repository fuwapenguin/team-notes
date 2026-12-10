// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'tn_note_service.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(tnNoteService)
final tnNoteServiceProvider = TnNoteServiceProvider._();

final class TnNoteServiceProvider
    extends $FunctionalProvider<TnNoteService, TnNoteService, TnNoteService>
    with $Provider<TnNoteService> {
  TnNoteServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'tnNoteServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$tnNoteServiceHash();

  @$internal
  @override
  $ProviderElement<TnNoteService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  TnNoteService create(Ref ref) {
    return tnNoteService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TnNoteService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TnNoteService>(value),
    );
  }
}

String _$tnNoteServiceHash() => r'c9e4606b17fc2cc1cbb8b9c0849df57286db9965';

@ProviderFor(teamNotes)
final teamNotesProvider = TeamNotesFamily._();

final class TeamNotesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Note>>,
          List<Note>,
          Stream<List<Note>>
        >
    with $FutureModifier<List<Note>>, $StreamProvider<List<Note>> {
  TeamNotesProvider._({
    required TeamNotesFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'teamNotesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$teamNotesHash();

  @override
  String toString() {
    return r'teamNotesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<Note>> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<List<Note>> create(Ref ref) {
    final argument = this.argument as String;
    return teamNotes(ref, teamId: argument);
  }

  @override
  bool operator ==(Object other) {
    return other is TeamNotesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$teamNotesHash() => r'a4ca55abd6c4822d771d25aaa55462f7384e45cb';

final class TeamNotesFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<Note>>, String> {
  TeamNotesFamily._()
    : super(
        retry: null,
        name: r'teamNotesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  TeamNotesProvider call({required String teamId}) =>
      TeamNotesProvider._(argument: teamId, from: this);

  @override
  String toString() => r'teamNotesProvider';
}
