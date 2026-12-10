// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'delete_team_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Its value turns true once the team is deleted, so the screen can tell its own delete from a team that vanished.

@ProviderFor(DeleteTeamController)
final deleteTeamControllerProvider = DeleteTeamControllerProvider._();

/// Its value turns true once the team is deleted, so the screen can tell its own delete from a team that vanished.
final class DeleteTeamControllerProvider
    extends $AsyncNotifierProvider<DeleteTeamController, bool> {
  /// Its value turns true once the team is deleted, so the screen can tell its own delete from a team that vanished.
  DeleteTeamControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'deleteTeamControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$deleteTeamControllerHash();

  @$internal
  @override
  DeleteTeamController create() => DeleteTeamController();
}

String _$deleteTeamControllerHash() =>
    r'e870edb439d8ef9a872114106a3936a01f49f1fc';

/// Its value turns true once the team is deleted, so the screen can tell its own delete from a team that vanished.

abstract class _$DeleteTeamController extends $AsyncNotifier<bool> {
  FutureOr<bool> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<bool>, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<bool>, bool>,
              AsyncValue<bool>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
