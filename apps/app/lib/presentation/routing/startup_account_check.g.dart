// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'startup_account_check.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Once auth restores a stored sign-in, asks Firebase in the background whether that account still exists. A fresh sign-in was just
/// checked by Firebase itself, so only the first restored user is checked.

@ProviderFor(startupAccountCheck)
final startupAccountCheckProvider = StartupAccountCheckProvider._();

/// Once auth restores a stored sign-in, asks Firebase in the background whether that account still exists. A fresh sign-in was just
/// checked by Firebase itself, so only the first restored user is checked.

final class StartupAccountCheckProvider
    extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  /// Once auth restores a stored sign-in, asks Firebase in the background whether that account still exists. A fresh sign-in was just
  /// checked by Firebase itself, so only the first restored user is checked.
  StartupAccountCheckProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'startupAccountCheckProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$startupAccountCheckHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return startupAccountCheck(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$startupAccountCheckHash() =>
    r'b266bc549aa0cb54e08977c06832a08ca909fb34';
