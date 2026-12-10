---
name: definition-of-done
description: The single checklist that decides when a feature or change is done - tests, analyze, localisation parity, accessibility, privacy review for sensitive changes, docs, release notes, telemetry and a rollback path. Used by feature-planner (plan acceptance), /new-feature (before reporting done) and launch-gate (release verdict). Use whenever someone asks "is this done?" or a plan needs exit criteria.
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://support.google.com/googleplay/android-developer/answer/6346149 https://developer.apple.com/help/app-store-connect/update-your-app/release-a-version-update-in-phases/"
---

# Definition of done

One list, used in three places: feature-planner copies the relevant items into a plan's exit
criteria, /new-feature checks them before it reports done, launch-gate checks them for everything
since the last release. A project may add items in `../../docs/development/production-checklist.md`; it may not remove
these.

Each item is **met**, **not applicable (reason)** or **open**. "Probably fine" is open. Evidence
is a command result, a file path or a link, not a statement.

## The checklist

### 1. Tests
- [ ] New behaviour has tests at the right level (unit for logic, widget or integration for UI
  flows, rules tests for security rules, emulator tests for backend triggers and callables).
- [ ] Bug fixes have a test that failed before the fix.
- [ ] `flutter test` passes. Evidence: the run output or CI link.
- [ ] Negative cases for access control: another user, another tenant, signed out.

### 2. Static checks
- [ ] `dart analyze` clean (no new warnings).
- [ ] Generated code regenerated and committed.

### 3. Localisation
- [ ] Every new user-facing string is in the localisation files for all locales in en, nl;
  no hard-coded text in UI code.
- [ ] Key parity: every locale has the same keys (the check-arb-parity hook or the project's
  check). Texts are written for each language, not left in the source language.
- [ ] Legally binding text (consent, terms, pricing, cancellation) was checked by compliance.

### 4. Accessibility
- [ ] Semantic labels on interactive and informative elements; tap targets and contrast meet the
  project's target; text scales without clipping. Follow the `accessibility-testing` skill.
- [ ] Market rules from the `accessibility-compliance` pack when installed.

### 5. Privacy and security
- [ ] Files matching lib/data/repositories/firebase_functions/** changed → a record in
  `../../docs/compliance/privacy-reviews/` covers this change (/privacy-review). Without it the
  change is not done.
- [ ] New third party or SDK that receives user data → sub-processor register and store privacy
  labels updated (see `supply-chain`).
- [ ] Threat model done when `secure-sdlc` triggers apply; mitigations tested.
- [ ] No secrets, tokens or personal data in code, logs or analytics events.

### 6. Documentation
- [ ] Developer docs updated where behaviour, setup, config or an API contract changed
  (documentation agent).
- [ ] An architecture decision was made → ADR written.
- [ ] Runbook updated if operations changed (new job, new alert, new failure mode).

### 7. Release notes
- [ ] User-visible change → release notes updated for every locale (`release-notes` skill).
  Internal-only change → nothing, or the fallback line.

### 8. Telemetry
- [ ] Errors reach none (debugPrint + ErrorReportingService seam) with enough context to act, and without personal data values.
- [ ] Events in the tracking plan are implemented in none with the agreed names, and
  only after consent where consent is required.
- [ ] The success metric of the feature can be measured; say where.

### 9. Rollback
- [ ] There is a way back, written down before release:
  - a feature flag or remote config switch that turns the feature off, or
  - a backend redeploy of the previous version through CI, and
  - data changes are backward compatible (old app versions keep working with the new data), or
    a migration has a tested reverse path.
- [ ] Mobile releases cannot be pulled back from devices. Google Play: a staged rollout can be
  halted (no new users get it), but users who already have the version stay on it; the fix is a
  new release. App Store: a phased release can be paused (up to 30 days in total), and anyone can
  still download the update manually. Plan the flag or the server-side switch for that reason.

## How each user applies it

- **feature-planner**: in the plan, list the items that apply with the concrete evidence expected
  (which tests, which locales, which events, which flag). Mark the rest not applicable with a reason.
- **/new-feature**: before reporting done, walk the list against the diff; report each item met,
  n/a or open. Sensitive paths without a privacy review: stop and tell the user to run
  `/privacy-review`.
- **launch-gate**: for every change since the last release, an open item is a HOLD unless
  the owner accepted it in writing; a missing privacy review for a sensitive change is a NO-GO.

## Report format

```
Definition of done: <feature or range>
1 Tests ............ met | n/a (<reason>) | open (<what>)   evidence: <link/path>
2 Static checks .... ...
...
9 Rollback ......... ...
Open items: <list with owner>
Not checked: <list>
```
