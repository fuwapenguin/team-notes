// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'rename_team_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(RenameTeamController)
final renameTeamControllerProvider = RenameTeamControllerProvider._();

final class RenameTeamControllerProvider
    extends $AsyncNotifierProvider<RenameTeamController, void> {
  RenameTeamControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'renameTeamControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$renameTeamControllerHash();

  @$internal
  @override
  RenameTeamController create() => RenameTeamController();
}

String _$renameTeamControllerHash() =>
    r'f6fa6ab7e59ced5c03f86d0ecd7658702d030ffa';

abstract class _$RenameTeamController extends $AsyncNotifier<void> {
  FutureOr<void> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<void>, void>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<void>, void>,
              AsyncValue<void>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
