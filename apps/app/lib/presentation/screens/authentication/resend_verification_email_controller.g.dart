// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'resend_verification_email_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The data is the number of seconds until another email may be sent; 0 means now.

@ProviderFor(ResendVerificationEmailController)
final resendVerificationEmailControllerProvider =
    ResendVerificationEmailControllerProvider._();

/// The data is the number of seconds until another email may be sent; 0 means now.
final class ResendVerificationEmailControllerProvider
    extends $AsyncNotifierProvider<ResendVerificationEmailController, int> {
  /// The data is the number of seconds until another email may be sent; 0 means now.
  ResendVerificationEmailControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'resendVerificationEmailControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() =>
      _$resendVerificationEmailControllerHash();

  @$internal
  @override
  ResendVerificationEmailController create() =>
      ResendVerificationEmailController();
}

String _$resendVerificationEmailControllerHash() =>
    r'b7198b830df0dad3702236db8e15b5a7d73013de';

/// The data is the number of seconds until another email may be sent; 0 means now.

abstract class _$ResendVerificationEmailController extends $AsyncNotifier<int> {
  FutureOr<int> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<int>, int>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<int>, int>,
              AsyncValue<int>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
