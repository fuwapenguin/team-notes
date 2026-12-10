// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'email_verification_status.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether the signed-in account's email is verified, for the router. Firebase sends no event when it changes, so a confirmed check
/// reports it through [markVerified].

@ProviderFor(EmailVerificationStatus)
final emailVerificationStatusProvider = EmailVerificationStatusProvider._();

/// Whether the signed-in account's email is verified, for the router. Firebase sends no event when it changes, so a confirmed check
/// reports it through [markVerified].
final class EmailVerificationStatusProvider
    extends $NotifierProvider<EmailVerificationStatus, bool> {
  /// Whether the signed-in account's email is verified, for the router. Firebase sends no event when it changes, so a confirmed check
  /// reports it through [markVerified].
  EmailVerificationStatusProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'emailVerificationStatusProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$emailVerificationStatusHash();

  @$internal
  @override
  EmailVerificationStatus create() => EmailVerificationStatus();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$emailVerificationStatusHash() =>
    r'3b471bea992dfac6a583d4e6e7ed9e8b9787e46e';

/// Whether the signed-in account's email is verified, for the router. Firebase sends no event when it changes, so a confirmed check
/// reports it through [markVerified].

abstract class _$EmailVerificationStatus extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
