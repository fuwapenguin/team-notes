// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'remove_member_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Removes a member, or the signed-in person themself when they leave. Its value is what the last call did, so the screen can tell
/// its own leave from a team that vanished.

@ProviderFor(RemoveMemberController)
final removeMemberControllerProvider = RemoveMemberControllerProvider._();

/// Removes a member, or the signed-in person themself when they leave. Its value is what the last call did, so the screen can tell
/// its own leave from a team that vanished.
final class RemoveMemberControllerProvider
    extends
        $AsyncNotifierProvider<RemoveMemberController, MemberRemovalOutcome?> {
  /// Removes a member, or the signed-in person themself when they leave. Its value is what the last call did, so the screen can tell
  /// its own leave from a team that vanished.
  RemoveMemberControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'removeMemberControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$removeMemberControllerHash();

  @$internal
  @override
  RemoveMemberController create() => RemoveMemberController();
}

String _$removeMemberControllerHash() =>
    r'94e94e8d5b359ce7f92bc101eb13d43bc4f12bbf';

/// Removes a member, or the signed-in person themself when they leave. Its value is what the last call did, so the screen can tell
/// its own leave from a team that vanished.

abstract class _$RemoveMemberController
    extends $AsyncNotifier<MemberRemovalOutcome?> {
  FutureOr<MemberRemovalOutcome?> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<AsyncValue<MemberRemovalOutcome?>, MemberRemovalOutcome?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<MemberRemovalOutcome?>,
                MemberRemovalOutcome?
              >,
              AsyncValue<MemberRemovalOutcome?>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
