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
