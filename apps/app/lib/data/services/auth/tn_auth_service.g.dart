// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'tn_auth_service.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(authRepository)
final authRepositoryProvider = AuthRepositoryProvider._();

final class AuthRepositoryProvider
    extends $FunctionalProvider<AuthRepository, AuthRepository, AuthRepository>
    with $Provider<AuthRepository> {
  AuthRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'authRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$authRepositoryHash();

  @$internal
  @override
  $ProviderElement<AuthRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AuthRepository create(Ref ref) {
    return authRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AuthRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AuthRepository>(value),
    );
  }
}

String _$authRepositoryHash() => r'37532e9b6efd620c960e05ad16436b6ba633b98e';

@ProviderFor(tnAuthService)
final tnAuthServiceProvider = TnAuthServiceProvider._();

final class TnAuthServiceProvider
    extends $FunctionalProvider<TnAuthService, TnAuthService, TnAuthService>
    with $Provider<TnAuthService> {
  TnAuthServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'tnAuthServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$tnAuthServiceHash();

  @$internal
  @override
  $ProviderElement<TnAuthService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  TnAuthService create(Ref ref) {
    return tnAuthService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TnAuthService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TnAuthService>(value),
    );
  }
}

String _$tnAuthServiceHash() => r'574a11214ba8687964f069bd32bef50ef01c903b';

@ProviderFor(authIdChanges)
final authIdChangesProvider = AuthIdChangesProvider._();

final class AuthIdChangesProvider
    extends $FunctionalProvider<AsyncValue<String?>, String?, Stream<String?>>
    with $FutureModifier<String?>, $StreamProvider<String?> {
  AuthIdChangesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'authIdChangesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$authIdChangesHash();

  @$internal
  @override
  $StreamProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<String?> create(Ref ref) {
    return authIdChanges(ref);
  }
}

String _$authIdChangesHash() => r'0f017f35b862e6a022fc45a96a914b5145d3aa6b';

@ProviderFor(currentUser)
final currentUserProvider = CurrentUserProvider._();

final class CurrentUserProvider
    extends $FunctionalProvider<AsyncValue<TnUser?>, TnUser?, Stream<TnUser?>>
    with $FutureModifier<TnUser?>, $StreamProvider<TnUser?> {
  CurrentUserProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currentUserProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currentUserHash();

  @$internal
  @override
  $StreamProviderElement<TnUser?> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<TnUser?> create(Ref ref) {
    return currentUser(ref);
  }
}

String _$currentUserHash() => r'a17a4c9ad61c1de16ee512ae2b352d4a7c98382a';
