// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'export_data_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(ExportDataController)
final exportDataControllerProvider = ExportDataControllerProvider._();

final class ExportDataControllerProvider
    extends $AsyncNotifierProvider<ExportDataController, AccountExport?> {
  ExportDataControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'exportDataControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$exportDataControllerHash();

  @$internal
  @override
  ExportDataController create() => ExportDataController();
}

String _$exportDataControllerHash() =>
    r'a0c6cf4b20e0141e44e6786a3dba69db6b5cbb3f';

abstract class _$ExportDataController extends $AsyncNotifier<AccountExport?> {
  FutureOr<AccountExport?> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<AccountExport?>, AccountExport?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<AccountExport?>, AccountExport?>,
              AsyncValue<AccountExport?>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
