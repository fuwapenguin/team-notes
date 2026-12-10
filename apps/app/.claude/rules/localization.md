---
paths:
  - "lib/presentation/**"
  - "lib/localization/**"
  - "lib/l10n/**"
  - "l10n.yaml"
---

# Localization: must-read rules

Supported locales: `en, nl`. All ARB files stay in sync: a user seeing another language's text
is a real bug, and `flutter gen-l10n` falls back silently instead of failing. Detail: the
`localization` skill.

## Every visible string through `context.loc`
Labels, buttons, tooltips, semantics labels, snack bars, dialogs, placeholders, empty and error
copy. One deliberate exception: `MaterialApp.title` is the per-flavor `FlavorConfig.appTitle`, which must equal
the Android launcher label; screens use the arb `appTitle`.
```dart
Text(context.loc.welcomeBack)          // not Text('Welcome back')
```
`context.loc` is the project's `BuildContext` extension; with `nullable-getter: false` in
`l10n.yaml` it never needs a null check.

## ARB files
- Add every key to every ARB file in the same change; check which one `l10n.yaml` names as
  `template-arb-file`. The check-arb-parity hook fails the turn on drift in either direction.
- Run `flutter gen-l10n` after every ARB change and commit the regenerated files with it.

## Keys
`lowerCamelCase`, descriptive (`itemDetailsTitle`, not `title1`), grouped by feature prefix
(`loginEmailLabel`, `loginSubmitButton`), errors with an `Error`/failure stem.

## Placeholders and plurals
```json
"itemsCount": "{count, plural, =0{No items} =1{1 item} other{{count} items}}",
"@itemsCount": {"placeholders": {"count": {"type": "int"}}}
```
Never concatenate translated fragments (`'${loc.dueIn} $days'`): word order differs per language.

## Errors
Every domain exception maps to a localized string. Three parts land together: the exception class,
the strings in every ARB, and the case in the project's exception-translation helper. Backend error
codes are never shown; they map to a domain exception first.

## Do not localise
Brand names, route names, collection names, error codes that appear only in logs.

## Formatting
`DateFormat` / `NumberFormat` with an explicit locale (`Localizations.localeOf(context)`), never the
device default.

## Legal text
Where one locale's text is legally binding for its users (consent, privacy, terms, privacy-related
errors), new strings in that locale get human review before launch. Machine translation is fine for
development only.

## Tests
Widget tests resolve strings through `ctx.loc`, never `find.text('literal')`, and assert screens
with copy in more than one locale (see the tests rule).
