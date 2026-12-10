// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'add_member_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(AddMemberController)
final addMemberControllerProvider = AddMemberControllerProvider._();

final class AddMemberControllerProvider
    extends $AsyncNotifierProvider<AddMemberController, void> {
  AddMemberControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'addMemberControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$addMemberControllerHash();

  @$internal
  @override
  AddMemberController create() => AddMemberController();
}

String _$addMemberControllerHash() =>
    r'398797863757facf483332923388bbf00d596e1f';

abstract class _$AddMemberController extends $AsyncNotifier<void> {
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
