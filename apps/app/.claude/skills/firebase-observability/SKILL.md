---
name: firebase-observability
description: Client-side observability for Team Notes with Firebase - Performance Monitoring (plugin setup, custom traces, HTTP metrics, turning collection on and off per consent, build-time disable) and Crashlytics basics, and when to use Crashlytics vs none (debugPrint + ErrorReportingService seam). Use when adding traces or crash reporting, wiring consent to data collection, or deciding where app errors go. Not for backend logs (use cloud-logging).
user-invocable: false
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://firebase.google.com/docs/perf-mon/flutter/get-started https://firebase.google.com/docs/perf-mon/custom-code-traces?platform=flutter https://firebase.google.com/docs/perf-mon/custom-network-traces?platform=flutter https://firebase.google.com/docs/perf-mon/disable-sdk?platform=flutter https://firebase.google.com/docs/perf-mon/disable-sdk?platform=android https://firebase.google.com/docs/perf-mon/disable-sdk?platform=ios https://firebase.google.com/docs/crashlytics/flutter/get-started https://firebase.google.com/docs/crashlytics/flutter/customize-crash-reports https://pub.dev/packages/firebase_performance"
---

# Firebase observability (app side)

Two Firebase products cover the app: **Performance Monitoring** (startup, network, custom
traces) and **Crashlytics** (crashes and non-fatal errors). Both are listed as no-cost on the
Firebase pricing page. Server-side logs and alerts live in `cloud-logging`; the error tracker
choice is below.

Before relying on an API here, check the installed plugin versions in `pubspec.yaml` and the
docs linked in the frontmatter. Versions move; this skill does not pin them.

## Who owns what
- Observability plan, SLOs, alert thresholds: reliability-engineer (`../../docs/ops/`).
- What counts as personal data, and which consent gates which SDK: data-architect and
  compliance. This skill implements their decision; it does not make it.

## Performance Monitoring setup
1. Firebase is already initialised per flavor (none (single emulator build)); see `firebase-gcp` and `flutter-flavors`.
2. `flutter pub add firebase_performance`
3. Run `flutterfire configure` again. For Android it adds the Performance Monitoring Gradle plugin.
4. Rebuild (`flutter run`). Adding the SDK also pulls in Remote Config as a dependency.

What you get automatically: app lifecycle data and HTTP/S network requests. Automatic
per-screen rendering traces are **not** available for individual Flutter screens; add custom
traces for the screens and flows that matter.

Data is batched on the device and sent about every 30 seconds and when the app returns to the
foreground. Expect a delay before data shows in the console. Debug filters: log tag
`FirebasePerformance` (Android), `Firebase/Performance` (iOS).

## Custom traces
```dart
final trace = FirebasePerformance.instance.newTrace('checkout_submit');
await trace.start();
try {
  // work to measure
  trace.incrementMetric('items', cart.length);
  trace.putAttribute('payment_method', method.name); // a category, never a person
} finally {
  await trace.stop();
}
```
Limits (from the docs):
- Trace name: max 100 characters, no leading/trailing whitespace, no leading underscore.
- Up to 32 metrics per trace (the default Duration counts as one).
- Up to 5 custom attributes per trace; attribute name max 32 characters.

Rules:
- Name traces after the flow, in snake_case, and keep a list of trace names in the repo docs
  so dashboards stay stable.
- Attributes are low-cardinality categories (plan tier, flavor, network type). Never a user id,
  email, name, free text or anything that identifies a person: the docs say custom attributes
  must not contain information that personally identifies an individual to Google.
- Always `stop()` in `finally`. A trace that never stops is lost.

## HTTP metrics
Automatic collection covers most HTTP/S requests, but some may be missed. For a request you must
measure (e.g. a third-party API through a custom client), wrap it:
```dart
final metric = FirebasePerformance.instance.newHttpMetric(url, HttpMethod.Post);
await metric.start();
try {
  final response = await client.post(Uri.parse(url), body: body);
  metric
    ..httpResponseCode = response.statusCode
    ..responsePayloadSize = response.contentLength
    ..responseContentType = response.headers['content-type'];
} finally {
  await metric.stop();
}
```
- Custom network traces take attributes but **not** custom metrics.
- Strip query strings that carry tokens or personal data from `url` before passing it.
- Callable Cloud Functions go through the Firebase SDK, not your HTTP client; measure them with a
  custom trace around the call if you need per-callable timings.

## Collection on/off (consent)
Runtime toggle (persists; the docs note a restart may be needed for a change to take effect):
```dart
await FirebasePerformance.instance.setPerformanceCollectionEnabled(consent.performance);
await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(consent.crashReports);
```
If collection must be **off until the user opts in**, disable it at build time and enable at
runtime after consent:

| Platform | Performance Monitoring | Crashlytics |
|---|---|---|
| Android `AndroidManifest.xml` `<meta-data>` | `firebase_performance_collection_enabled` = `false` | `firebase_crashlytics_collection_enabled` = `false` |
| iOS `Info.plist` | `firebase_performance_collection_enabled` = `false` | `FirebaseCrashlyticsCollectionEnabled` = `false` |

- `firebase_performance_collection_deactivated` = `true` (Android manifest or iOS plist) switches
  Performance Monitoring off with **no** runtime re-enable. Use it only for a build that must
  never report (e.g. an internal test flavor).
- Android Gradle plugin: `instrumentationEnabled false` per build type, or
  `firebasePerformanceInstrumentationEnabled=false` in `gradle.properties` (wins over the
  extension), stops automatic HTTP/S instrumentation. A full disable needs both plugin and library off.
- Wire the toggles to the single consent source the app already has (see `consent-management`
  when installed). Re-apply on every app start, after the consent provider has loaded.
- Dev flavor: decide once whether dev reports; write it in the flavor config, not ad hoc.

## Crashlytics basics
Setup: `flutter pub add firebase_crashlytics` (Analytics is needed for breadcrumb logs).
```dart
FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
PlatformDispatcher.instance.onError = (error, stack) {
  FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
  return true;
};
```
- Non-fatals: `recordError(e, s, reason: ...)` in catch blocks. Only the eight most recent
  non-fatals per session are kept.
- Custom keys: up to 64 pairs, each up to 1 kB. Logs: 64 kB per session, oldest dropped.
- Put variable values (ids, timestamps) in custom keys, not in the exception message, so issues
  group correctly.
- `setUserIdentifier`: use an opaque internal id or a hash, never email or name. Clearing it does
  not delete existing records (that needs Firebase support), so do not set it before consent.
- Obfuscated builds (`--obfuscate --split-debug-info=<dir>`): upload symbols for Android with the
  Firebase CLI **before** the first crash from that build; Apple dSYMs upload automatically with
  recent Flutter and plugin versions. Add the upload step to the release pipeline.

## Crashlytics or none (debugPrint + ErrorReportingService seam)?
Pick one primary home for app crashes so triage has one queue. Inference, not a vendor claim:

| Need | Crashlytics | none (debugPrint + ErrorReportingService seam) (e.g. Sentry) |
|---|---|---|
| Free, Firebase-native, crash-free users metric | yes | depends on plan |
| Same tool for app **and** backend errors, one release view | no (app only) | yes |
| Fine-grained PII scrubbing before send (`beforeSend`) | limited | yes |
| User feedback form tied to an event | no | yes |

- If none (debugPrint + ErrorReportingService seam) is Sentry, follow `sentry` and keep Crashlytics off (or only one of them
  reporting fatal errors), otherwise both handlers race for `FlutterError.onError`.
- Running both on purpose (e.g. during a migration): chain the handlers explicitly and set an
  end date for the overlap.
- Either way, the error tool is a sub-processor: it belongs in the vendor register
  (compliance-drafter) with its data location.

## Checklist for a change
- [ ] New trace/metric names added to the trace list in the repo docs.
- [ ] No personal data in trace names, attributes, URLs, custom keys, logs or messages.
- [ ] Collection toggles follow the consent source; build-time defaults match the consent model.
- [ ] Symbol upload is part of the release build for every obfuscated target.
- [ ] Verified in the console on a dev build (data can take a while to appear).

## References
- `references/consent-wiring.md`: one pattern for applying consent to all telemetry SDKs.
