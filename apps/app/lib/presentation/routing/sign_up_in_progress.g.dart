// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'sign_up_in_progress.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Holds the router on sign-up until the profile is written, so a failed write is shown there.

@ProviderFor(SignUpInProgress)
final signUpInProgressProvider = SignUpInProgressProvider._();

/// Holds the router on sign-up until the profile is written, so a failed write is shown there.
final class SignUpInProgressProvider
    extends $NotifierProvider<SignUpInProgress, bool> {
  /// Holds the router on sign-up until the profile is written, so a failed write is shown there.
  SignUpInProgressProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'signUpInProgressProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$signUpInProgressHash();

  @$internal
  @override
  SignUpInProgress create() => SignUpInProgress();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$signUpInProgressHash() => r'993290be61561774aba8fda8f0a101f85e271cb7';

/// Holds the router on sign-up until the profile is written, so a failed write is shown there.

abstract class _$SignUpInProgress extends $Notifier<bool> {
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
