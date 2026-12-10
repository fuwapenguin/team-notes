// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'verify_email_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The address the verification link went to; follows the sign-in state rather than caching it.

@ProviderFor(verifyEmailAddress)
final verifyEmailAddressProvider = VerifyEmailAddressProvider._();

/// The address the verification link went to; follows the sign-in state rather than caching it.

final class VerifyEmailAddressProvider
    extends $FunctionalProvider<String?, String?, String?>
    with $Provider<String?> {
  /// The address the verification link went to; follows the sign-in state rather than caching it.
  VerifyEmailAddressProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'verifyEmailAddressProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$verifyEmailAddressHash();

  @$internal
  @override
  $ProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  String? create(Ref ref) {
    return verifyEmailAddress(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$verifyEmailAddressHash() =>
    r'5e2b20fc5172479cc98e50495ac42468ce0db9c4';

@ProviderFor(VerifyEmailController)
final verifyEmailControllerProvider = VerifyEmailControllerProvider._();

final class VerifyEmailControllerProvider
    extends $AsyncNotifierProvider<VerifyEmailController, void> {
  VerifyEmailControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'verifyEmailControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$verifyEmailControllerHash();

  @$internal
  @override
  VerifyEmailController create() => VerifyEmailController();
}

String _$verifyEmailControllerHash() =>
    r'359e0381f8a7fca1295d2e615324afb78b378816';

abstract class _$VerifyEmailController extends $AsyncNotifier<void> {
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
