// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'firebase_functions_account_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(accountFunctionsRepository)
final accountFunctionsRepositoryProvider =
    AccountFunctionsRepositoryProvider._();

final class AccountFunctionsRepositoryProvider
    extends
        $FunctionalProvider<
          AccountFunctionsRepository,
          AccountFunctionsRepository,
          AccountFunctionsRepository
        >
    with $Provider<AccountFunctionsRepository> {
  AccountFunctionsRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'accountFunctionsRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$accountFunctionsRepositoryHash();

  @$internal
  @override
  $ProviderElement<AccountFunctionsRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AccountFunctionsRepository create(Ref ref) {
    return accountFunctionsRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AccountFunctionsRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AccountFunctionsRepository>(value),
    );
  }
}

String _$accountFunctionsRepositoryHash() =>
    r'0d8400665b39714feb6007c8db193afef88f0ddd';
