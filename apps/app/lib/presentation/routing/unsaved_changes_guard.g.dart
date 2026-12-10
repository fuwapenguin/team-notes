// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'unsaved_changes_guard.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(unsavedChangesGuard)
final unsavedChangesGuardProvider = UnsavedChangesGuardProvider._();

final class UnsavedChangesGuardProvider
    extends
        $FunctionalProvider<
          UnsavedChangesGuard,
          UnsavedChangesGuard,
          UnsavedChangesGuard
        >
    with $Provider<UnsavedChangesGuard> {
  UnsavedChangesGuardProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'unsavedChangesGuardProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$unsavedChangesGuardHash();

  @$internal
  @override
  $ProviderElement<UnsavedChangesGuard> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  UnsavedChangesGuard create(Ref ref) {
    return unsavedChangesGuard(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(UnsavedChangesGuard value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<UnsavedChangesGuard>(value),
    );
  }
}

String _$unsavedChangesGuardHash() =>
    r'9f75b615994bd8aa1036aa8e3f1551575eef6c58';
