---
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://firebase.google.com/docs/perf-mon/disable-sdk?platform=flutter https://firebase.google.com/docs/crashlytics/flutter/customize-crash-reports https://docs.sentry.io/platforms/dart/guides/flutter/configuration/options/"
---

# Applying consent to telemetry SDKs (Flutter)

One place decides what telemetry may run. Every SDK reads from it. No SDK call sits in a widget.

## Shape
```dart
class TelemetryConsent {
  const TelemetryConsent({required this.crashReports, required this.performance});
  final bool crashReports;
  final bool performance;
}

class TelemetryGate {
  TelemetryGate(this._perf, this._crashlytics);
  final FirebasePerformance _perf;
  final FirebaseCrashlytics _crashlytics;

  Future<void> apply(TelemetryConsent c) async {
    await _perf.setPerformanceCollectionEnabled(c.performance);
    await _crashlytics.setCrashlyticsCollectionEnabled(c.crashReports);
  }
}
```
- Provide `TelemetryGate` through the app's DI (a Riverpod provider when the project uses it).
- Call `apply` at startup after the consent store has loaded, and again whenever consent changes.
- Build-time defaults (manifest / plist) are `false` when the consent model is opt-in, so nothing
  is sent between process start and `apply`.

## Sentry
`sentry_flutter` has no runtime collection toggle like the Firebase ones. Options:
- Initialise Sentry only after consent (wrap `SentryFlutter.init` in the consent check). Crashes
  before init are not reported; accept that or treat crash reporting as legitimate interest per
  the compliance decision.
- Or initialise always and drop events in `beforeSend` while consent is false (returning `null`
  drops the event). The SDK still starts; confirm with compliance that this is acceptable.

## Tests
- Unit-test `TelemetryGate.apply` with fakes: consent false calls both setters with `false`.
- One widget/integration test that the gate runs on startup before the first screen.

## Not here
Which purposes need consent, and the legal basis, are compliance decisions
(`consent-management` and the market packs when installed).
