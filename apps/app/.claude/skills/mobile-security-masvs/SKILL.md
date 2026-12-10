---
name: mobile-security-masvs
description: OWASP MASVS checks for Flutter apps, per control group (storage, crypto, auth, network, platform, code, resilience, privacy) with Flutter, Android and iOS how-to - secure storage, backup rules, cleartext and pinning config, obfuscation limits, screenshots, WebViews, deep links. Use when designing or reviewing a feature that stores, sends or shows sensitive data on the device, before a release security review, or to pick a MAS profile.
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://mas.owasp.org/MASVS/ https://github.com/OWASP/masvs/releases https://github.com/OWASP/masvs/blob/master/OWASP_MASVS.yaml https://mas.owasp.org/Profiles/ https://docs.flutter.dev/deployment/obfuscate https://pub.dev/packages/flutter_secure_storage https://developer.android.com/privacy-and-security/security-config https://developer.android.com/identity/data/autobackup https://developer.android.com/reference/android/view/WindowManager.LayoutParams https://developer.apple.com/documentation/bundleresources/information-property-list/nsapptransportsecurity https://api.dart.dev/dart-math/Random/Random.secure.html https://firebase.google.com/docs/app-check/flutter/default-providers"
---

# Mobile security (OWASP MASVS) for Flutter

OWASP MASVS is the standard for mobile app security; the MASTG is its testing guide. Latest MASVS
release at the `verified` date: **v2.1.0**. Each control below is quoted from the MASVS; the
how-to under it is for a Flutter app on Android and iOS.

## Pick a profile first

| Profile | Attacker model (MAS) | Use when |
|---|---|---|
| MAS-L1 | Other apps on the device are adversaries | Every app |
| MAS-L2 | The OS cannot be trusted; attacker may have physical access | Location, payment, health, access tokens, sensitive functionality |
| MAS-R | The device user is the attacker (reverse engineers, cheaters) | Business logic or IP worth protecting from the user |
| MAS-P | Protecting users' personal data (not attacker-centric) | Every app that handles personal data |

MAS examples: a news or calendar app → L1+P; health, messenger, sport → L2+P; banking, insurance,
games with purchases → L2+P+R. A threat model (`secure-sdlc`) beats a default profile. Record the
chosen profile in the security docs.

## MASVS-STORAGE

- **STORAGE-1** The app securely stores sensitive data.
- **STORAGE-2** The app prevents leakage of sensitive data.

How-to:
- Tokens, keys and small secrets go in `flutter_secure_storage` (iOS/macOS Keychain; Android
  Keystore-based ciphers in current versions). Never in `shared_preferences`, plain files, SQLite
  without encryption, or Firestore offline cache fields you did not mean to persist.
- iOS Keychain accessibility: keep the plugin's default `unlocked` (values readable only while the
  device is unlocked); use `first_unlock` or `first_unlock_this_device` only when background
  access needs it, and write down why.
- Android Auto Backup is on by default for apps targeting API 23+ (`android:allowBackup` defaults
  to `true`). Set it explicitly. Either `allowBackup="false"`, or exclude sensitive files with
  `android:dataExtractionRules` (API 31+) **and** `android:fullBackupContent` (API 30 and lower).
  The secure-storage plugin documents a `Failed to unwrap key` error after a restore when its
  preferences are backed up; exclude them.
- Logs: no tokens, personal data values or full payloads in `print`/`debugPrint`/`log`, crash
  reports or analytics events. Release builds included.
- Clipboard, keyboard caches and temporary files: mark sensitive text fields (passwords, codes) as
  such so keyboards do not learn them; delete temp files after use.
- Screenshots and app switcher: on Android, `FLAG_SECURE` keeps a window out of screenshots and
  non-secure displays. Use it for screens with highly sensitive data (L2). On iOS, hide
  sensitive content when the app goes to the background so the app-switcher snapshot does not show
  it; check the current iOS options for screen-capture protection before claiming more.

## MASVS-CRYPTO

- **CRYPTO-1** The app employs current strong cryptography and uses it according to industry best
  practices.
- **CRYPTO-2** The app performs key management according to industry best practices.

How-to:
- Do not write crypto. Use the platform (TLS, Keychain/Keystore) or a vetted package; vet it with
  `supply-chain`.
- No keys or secrets in the app bundle, `--dart-define`, assets or source. Flutter's own docs call
  storing secrets in an app a poor security practice. Server secrets stay on the server.
- Random values for security (nonces, ids) from a cryptographically secure generator
  (`Random.secure()` in Dart), never `Random()`.

## MASVS-AUTH

- **AUTH-1** The app uses secure authentication and authorization protocols and follows the
  relevant best practices.
- **AUTH-2** The app performs local authentication securely according to the platform best
  practices.
- **AUTH-3** The app secures sensitive operations with additional authentication.

How-to:
- Authorization is enforced on the server and in security rules; the app only hides UI.
- Use the identity provider's SDK flows (e.g. Firebase Auth); no custom password handling.
- Local biometrics unlock something stored on the device (a key in Keychain/Keystore bound to
  biometrics), not a boolean the app checks. A biometric prompt alone is not authentication to the
  backend.
- Sensitive operations (change email, payout details, delete account, large payments): require
  recent sign-in or a second factor, checked server-side.

## MASVS-NETWORK

- **NETWORK-1** The app secures all network traffic according to the current best practices.
- **NETWORK-2** The app performs identity pinning for all remote endpoints under the developer's
  control.

How-to:
- Android: apps targeting API 28+ block cleartext by default. Do not add a `cleartextTrafficPermitted="true"`
  `domain-config` in release; use `debug-overrides` for debug-only CAs (trusted only when the app
  is debuggable). From API 24, user-added CAs are not trusted unless declared.
- iOS: App Transport Security requires HTTPS for URL-loading-system connections. Every
  `NSAppTransportSecurity` exception in `Info.plist` needs a reason; scope exceptions per domain,
  never `NSAllowsArbitraryLoads` in release.
- Pinning (L2): Android supports `pin-set` in the network security config (SHA-256 of the
  SubjectPublicKeyInfo); always include a backup pin, and know that an `expiration` date turns
  pinning off after it. Whether Dart's own HTTP stack (`dart:io` `HttpClient`, `package:http`)
  honours the Android network security config or iOS ATS pinning keys is **OPEN** (not confirmed
  from primary docs); test it on a device with a proxy before relying on it, or pin in Dart.
- Pinning without a rotation plan breaks the app when certificates change. Decide with the owner
  whether L2 pinning is worth that for this app.

## MASVS-PLATFORM

- **PLATFORM-1** The app uses IPC mechanisms securely.
- **PLATFORM-2** The app uses WebViews securely.
- **PLATFORM-3** The app uses the user interface securely.

How-to:
- Deep links and App Links / Universal Links are untrusted input: validate every parameter, never
  act (pay, delete, sign in) on a link without user confirmation, and verify the domain
  association files.
- Android: exported components (`android:exported="true"`) only where needed; check what plugins
  add to the merged manifest.
- WebViews: JavaScript off unless needed; load only your own HTTPS origins; no JavaScript bridge
  exposed to third-party content; no file access.
- UI: mask sensitive input, hide sensitive screens in the app switcher, confirm destructive
  actions.

## MASVS-CODE

- **CODE-1** The app requires an up-to-date platform version.
- **CODE-2** The app has a mechanism for enforcing app updates.
- **CODE-3** The app only uses software components without known vulnerabilities.
- **CODE-4** The app validates and sanitizes all untrusted inputs.

How-to:
- Set `minSdk` and the iOS deployment target deliberately; review them yearly.
- Forced update: a minimum supported version in remote config or a backend check, with a blocking
  "please update" screen. Test it before you need it.
- Dependencies: `dependency-upgrade` and `supply-chain`; OSV advisories in CI
  (`ci-security-controls`).
- Validate input at the boundary (forms, deep links, files, push payloads) and again on the server.
- Release builds: no debug flags, test endpoints, verbose logging or dev menus.

## MASVS-RESILIENCE (MAS-R only)

- **RESILIENCE-1** The app validates the integrity of the platform.
- **RESILIENCE-2** The app implements anti-tampering mechanisms.
- **RESILIENCE-3** The app implements anti-static analysis mechanisms.
- **RESILIENCE-4** The app implements anti-dynamic analysis techniques.

How-to:
- Obfuscation: `flutter build <target> --obfuscate --split-debug-info=<dir>` (release builds; not
  supported for web). It only renames symbols; it does not encrypt resources or stop reverse
  engineering. Enum names are not obfuscated. Keep the symbols files per release (needed for
  `flutter symbolize` and crash tools) and never ship them. Code that relies on type names
  (`runtimeType.toString()`) breaks.
- Platform and app integrity: attest app and device on the backend (Firebase App Check; its
  Flutter default providers are Play Integrity on Android, DeviceCheck on Apple platforms and
  reCAPTCHA v3 on web, and App Attest can be selected for Apple; see the `app-check` skill). Client-side root or jailbreak checks are
  signals, not controls.
- Resilience raises cost for the attacker; it never replaces server-side checks.

## MASVS-PRIVACY

- **PRIVACY-1** The app minimizes access to sensitive data and resources.
- **PRIVACY-2** The app prevents identification of the user.
- **PRIVACY-3** The app is transparent about data collection and usage.
- **PRIVACY-4** The app offers user control over their data.

How-to:
- Ask for each permission when the feature needs it, with a reason; remove permissions plugins
  add but you do not use (merged manifest, `Info.plist` usage strings).
- No device identifiers or precise location unless the feature needs them.
- Store privacy labels (App Store privacy details, Play data safety) match what the app and every
  SDK collect. Legal duties (consent, export, deletion) come from the compliance agent and the
  market packs; data-flow facts from the data-architect agent.

## Review output

```
Profile: MAS-L1+P (reason)
| Control | Status (pass / fail / n/a / not checked) | Evidence (file:line, config, device test) | Fix |
```
Report every control in the chosen profile; "not checked" is allowed, silence is not.
