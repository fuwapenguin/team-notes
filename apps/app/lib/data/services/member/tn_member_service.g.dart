// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'tn_member_service.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(tnMemberService)
final tnMemberServiceProvider = TnMemberServiceProvider._();

final class TnMemberServiceProvider
    extends
        $FunctionalProvider<TnMemberService, TnMemberService, TnMemberService>
    with $Provider<TnMemberService> {
  TnMemberServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'tnMemberServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$tnMemberServiceHash();

  @$internal
  @override
  $ProviderElement<TnMemberService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  TnMemberService create(Ref ref) {
    return tnMemberService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TnMemberService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TnMemberService>(value),
    );
  }
}

String _$tnMemberServiceHash() => r'5c2862556fda2bcd8dad197224b9e4e7127be5c8';
