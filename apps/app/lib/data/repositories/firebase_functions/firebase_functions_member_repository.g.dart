// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'firebase_functions_member_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(memberFunctionsRepository)
final memberFunctionsRepositoryProvider = MemberFunctionsRepositoryProvider._();

final class MemberFunctionsRepositoryProvider
    extends
        $FunctionalProvider<
          MemberFunctionsRepository,
          MemberFunctionsRepository,
          MemberFunctionsRepository
        >
    with $Provider<MemberFunctionsRepository> {
  MemberFunctionsRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'memberFunctionsRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$memberFunctionsRepositoryHash();

  @$internal
  @override
  $ProviderElement<MemberFunctionsRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  MemberFunctionsRepository create(Ref ref) {
    return memberFunctionsRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(MemberFunctionsRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<MemberFunctionsRepository>(value),
    );
  }
}

String _$memberFunctionsRepositoryHash() =>
    r'06bd8fbd86fedf9bfcf4c848e430dde3370079ba';
