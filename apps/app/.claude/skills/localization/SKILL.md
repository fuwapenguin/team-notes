---
name: localization
description: Flutter gen-l10n localization workflow for Team Notes — ARB files for en, nl, the context.loc extension, key naming, placeholders and ICU plurals, date/number formatting, ARB parity checks, and what never gets localized. Use whenever adding, renaming, changing or reviewing user-facing text, or touching anything under lib/localization/.
---

# Localization

Team Notes uses Flutter's built-in `gen-l10n` pipeline. Source strings live in ARB files,
generated bindings are read through `context.loc.*`, and every user-facing string is localized.
Supported locales: **en, nl**. Even a single-locale app keeps the full plumbing, so adding a
language later is a translation job, not a rewrite.

## Hard rules

1. **No user-facing literal in a widget.** Not in `Text('…')`, not in a button `label:`, not in a
   `SnackBar`, dialog or validation message. Always `context.loc.<key>`.
2. **Every key goes into every ARB file** (en, nl) in the same change.
3. **Run `flutter gen-l10n` after every ARB edit** (`fvm flutter gen-l10n` if the repo pins Flutter
   with FVM) and commit the ARB files and the regenerated `.dart` files together.
4. **Never concatenate translated fragments.** One ARB entry with placeholders.
5. **Never show `enum.toString()`, `exception.toString()` or `error.toString()`** to a user. Map to
   a `context.loc` string.
6. **Never edit `app_localizations*.dart` by hand** — the next `gen-l10n` run overwrites it.

## Setup

`l10n.yaml` at the project root:

```yaml
arb-dir: lib/localization
template-arb-file: app_<template>.arb   # one of en, nl; read the real value before editing
output-localization-file: app_localizations.dart
nullable-getter: false
```

```
lib/localization/
  app_<locale>.arb             one per locale in en, nl; one of them is the template
  app_localizations.dart       generated — committed, never edited
  app_localizations_<l>.dart   generated — committed, never edited
  localization_context.dart    the context.loc extension (hand-written)
```

```dart
extension LocalizationContext on BuildContext {
  AppLocalizations get loc => AppLocalizations.of(this);
}
```

- `nullable-getter: false` makes `AppLocalizations.of(context)` non-null, so `context.loc` is never
  null — never null-check it.
- Import `localization_context.dart`, not `app_localizations.dart`, in widgets. `context.loc` is the
  project idiom.
- Put `"@@locale": "<code>"` at the top of each ARB file.

## The template locale decides how drift fails

Check `template-arb-file` first. It drives code generation, and it changes what a missing key does:

- **Key in the template, missing from another locale:** `gen-l10n` does not fail. Users of that
  locale silently see the template's text.
- **Key in another locale, missing from the template:** no getter is generated, so
  `context.loc.newKey` does not exist.

Neither case breaks `gen-l10n`. That silent fallback is how locale drift keeps coming back, so
parity must be enforced by a check, not by memory:

- A **parity test** in `flutter test` (runs in CI and pre-push) comparing message keys across
  all ARB files both ways. Template: [arb-parity-test.md](arb-parity-test.md).
- A **`check-arb-parity` Stop hook** (library hook) for instant in-session feedback.

Compare message keys only. `@key` metadata blocks may differ: placeholder metadata is required in
the template and optional in the other files. If the parity check fails, add the missing key; do
not work around the check.

## Key naming

- `lowerCamelCase`, no spaces, **no underscores**.
- Descriptive: `recipeDetailsTitle`, not `title1`.
- **Feature/screen prefix** for everything feature-specific: `loginEmailLabel`,
  `loginPasswordLabel`, `loginSubmitButton`.
- **Shared atoms** — truly generic single words (`save`, `cancel`, `retry`, `close`, `yes`, `no`,
  `search`, `delete`) are an intentional unprefixed tier. Reuse them instead of minting
  `featureSave`; do not mass-rename that tier.
- **Action before noun** for buttons: `saveProfile`, `deleteItem`, `uploadAvatar`.
- **Errors** carry a clear stem: `error*` or named by the rule (`passwordNeedsAtLeastOneNumber`).
- **Status labels follow the enum**: `statusDraft`, `statusCompleted`.
- **Keep keys reasonably short.** A whole sentence as a key is searchable but unwieldy.
- **No formatting baked into a string** — no trailing colons, no `*` for required fields. If a
  form widget appends the `*` itself, writing it into the ARB doubles it.

## ARB syntax

Simple key (no metadata needed):

```json
{ "save": "Save" }
```

Placeholder:

```json
{
  "itemCount": "{count} items",
  "@itemCount": {
    "placeholders": { "count": { "type": "int" } }
  }
}
```

```dart
Text(context.loc.itemCount(items.length))
```

Placeholder types: `String` (pre-formatted text, names), `int`, `num` / `double`, `DateTime`
(with a `format`, e.g. `yMMMd`). Declare a `type`; without one the parameter is `Object`.

Plural (ICU):

```json
{
  "itemsCount": "{count, plural, =0{No items} =1{1 item} other{{count} items}}",
  "@itemsCount": {
    "placeholders": { "count": { "type": "int" } }
  }
}
```

Use an ICU plural whenever text depends on a count. Never `if (count == 1)` in Dart.

## Never concatenate

```dart
// Wrong: word order differs between languages
'${context.loc.dueIn} $days ${context.loc.days}'

// Right: one entry with a placeholder
context.loc.dueInDays(days)
```

## Dates, numbers and money

Always pass an explicit locale. The device default means two users who picked the same app language
see different formats.

```dart
final locale = Localizations.localeOf(context).toString();
DateFormat.yMMMd(locale).format(date);
DateFormat.yMMMd(locale).add_Hm().format(dateTime);
NumberFormat.currency(locale: locale, name: currencyCode).format(amount);
```

Either format in Dart and pass a `String` placeholder, or declare a typed `DateTime` placeholder
with a `format` in the ARB. Never `.toString()` a date or amount. Relative times ("3 minutes ago")
are ARB plurals, not hand-built strings.

## Off the widget tree

Where there is no `BuildContext` (a service, a PDF builder, an enum label, a test helper), take
`AppLocalizations` as a parameter: `Status.label(AppLocalizations loc)`. Do not reach for a global
navigator key's `currentContext` to fetch localizations — it breaks in tests and before the first
frame.

## Never hardcode user text in models

Default values such as `@Default('Well done!') String message` in a domain entity do not follow the
user's locale. Leave the stored value empty and resolve the default through `context.loc` when
rendering.

## Never localize

- The product / brand name.
- Route names and path segments.
- Database collection and field names.
- Backend error codes — they map to a typed domain exception, and the exception maps to a string
  (see `error-handling`).
- `Exception.message` and log text — developer strings.

## Locale selection

1. The user's in-app setting (persisted).
2. The device locale, if it is one of en, nl.
3. The fallback locale.

## RTL readiness

Write layouts direction-aware even if every current locale is LTR: `EdgeInsetsDirectional`,
`AlignmentDirectional`, `TextAlign.start` / `end`, never `left` / `right` for horizontal placement.

## Copy quality

- Each locale must read as written in that language, not translated. Keep a project terminology
  table (domain terms, formal vs informal address) in the project docs and follow it.
- If the project has a brand-voice guide, write ARB copy in that voice. Legal and compliance text is
  the exception: plain and accurate.
- Legal text (privacy notices, consent, terms) in the governing language must be reviewed by a
  person before launch. Machine translation is fine during development, not in production.
- When you add a backend error code, add its message in the same change, and keep a generic
  fallback for unknown codes.

## Tests

- Never assert raw strings: `find.text('Welcome')` breaks the moment the copy changes.
- Pump a `MaterialApp` with the localization delegates and resolve through the test context:

```dart
final ctx = tester.element(find.byType(DetailScreen));
expect(find.text(ctx.loc.detailTitle), findsOneWidget);
```

- For screens with real copy, assert in every locale in en, nl, not only the template.

## Forbidden

- `Text('Login')`, `SnackBar(content: Text('Saved!'))` — use `context.loc`.
- `throw Exception('Not found')` shown to the user — typed exception, mapped via `context.loc`.
- A key added to only some ARB files.
- ARB changes committed without the regenerated output, or regenerated output not committed (CI
  then builds against a stale `app_localizations.dart`).
- Hand edits to generated files.
- Concatenated fragments, `if (count == 1)` plurals, `DateFormat` without a locale.

## Checklist

- [ ] Key added to every ARB file in en, nl; parity check green
- [ ] Key is `lowerCamelCase`, prefixed (or a reused shared atom), no formatting in the value
- [ ] Placeholders / ICU plurals instead of concatenation
- [ ] `flutter gen-l10n` run; ARB + generated files committed together
- [ ] Consumed via `context.loc.*` (or an `AppLocalizations` parameter off the widget tree)
- [ ] Dates, numbers, money formatted with an explicit locale
- [ ] Copy reads natively in each locale; legal text reviewed

## Related skills

- `error-handling` — every domain exception needs its string here
- `ui-components` — `label:` parameters and what the widgets append themselves
- `unit-testing` — locale-aware assertions
- `freezed-models` — enum label methods
