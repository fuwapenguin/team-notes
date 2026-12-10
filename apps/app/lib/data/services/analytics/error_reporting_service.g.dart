// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'error_reporting_service.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(crashReporter)
final crashReporterProvider = CrashReporterProvider._();

final class CrashReporterProvider
    extends $FunctionalProvider<CrashReporter, CrashReporter, CrashReporter>
    with $Provider<CrashReporter> {
  CrashReporterProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'crashReporterProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$crashReporterHash();

  @$internal
  @override
  $ProviderElement<CrashReporter> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  CrashReporter create(Ref ref) {
    return crashReporter(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CrashReporter value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CrashReporter>(value),
    );
  }
}

String _$crashReporterHash() => r'9a006ace01485dd918db9f7ace96929502322a5e';

@ProviderFor(errorReportingService)
final errorReportingServiceProvider = ErrorReportingServiceProvider._();

final class ErrorReportingServiceProvider
    extends
        $FunctionalProvider<
          ErrorReportingService,
          ErrorReportingService,
          ErrorReportingService
        >
    with $Provider<ErrorReportingService> {
  ErrorReportingServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'errorReportingServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$errorReportingServiceHash();

  @$internal
  @override
  $ProviderElement<ErrorReportingService> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ErrorReportingService create(Ref ref) {
    return errorReportingService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ErrorReportingService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ErrorReportingService>(value),
    );
  }
}

String _$errorReportingServiceHash() =>
    r'efab6579e149b9e5b0fdf4afe4d8ee46b21d34d0';
