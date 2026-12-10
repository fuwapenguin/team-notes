// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'create_team_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(CreateTeamController)
final createTeamControllerProvider = CreateTeamControllerProvider._();

final class CreateTeamControllerProvider
    extends $AsyncNotifierProvider<CreateTeamController, String?> {
  CreateTeamControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'createTeamControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$createTeamControllerHash();

  @$internal
  @override
  CreateTeamController create() => CreateTeamController();
}

String _$createTeamControllerHash() =>
    r'b20f1b806ceecaecc5b0b7934f7629747fb2e083';

abstract class _$CreateTeamController extends $AsyncNotifier<String?> {
  FutureOr<String?> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<String?>, String?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<String?>, String?>,
              AsyncValue<String?>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
