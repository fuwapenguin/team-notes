// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'tn_account_service.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(tnAccountService)
final tnAccountServiceProvider = TnAccountServiceProvider._();

final class TnAccountServiceProvider
    extends
        $FunctionalProvider<
          TnAccountService,
          TnAccountService,
          TnAccountService
        >
    with $Provider<TnAccountService> {
  TnAccountServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'tnAccountServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$tnAccountServiceHash();

  @$internal
  @override
  $ProviderElement<TnAccountService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  TnAccountService create(Ref ref) {
    return tnAccountService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TnAccountService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TnAccountService>(value),
    );
  }
}

String _$tnAccountServiceHash() => r'1cf539ebf5527cda874bf0b8a224f2fec5e707eb';
