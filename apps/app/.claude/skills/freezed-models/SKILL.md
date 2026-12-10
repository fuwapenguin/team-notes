---
name: freezed-models
description: Freezed + json_serializable model conventions for Team Notes — class shape (Freezed 3 `sealed`/`abstract` keyword), `fromJson`, `@Default`, `explicitToJson` for nested models, Firestore `Timestamp` conversion (`@TimestampConverter`), camelCase enum serialization with no `@JsonValue`, safe schema evolution, and the build_runner workflow. Use when adding or changing a domain entity, an enum that is persisted, or any class annotated with @freezed.
---

# Freezed models

Domain entities are immutable Freezed classes with json_serializable. Any model that
round-trips through Firestore (or another JSON store) needs `fromJson`/`toJson` and the
right converters.

Before you write anything, open two existing entities in `lib/domain/` and the
`pubspec.yaml`. The codebase wins over this skill when they disagree on a project-level
choice (class keyword, `fromJson` map type, timestamp strategy). Never mix two strategies
in one project.

## Versions

Written for **Freezed 3.x** with **json_serializable 6.x**. Check `pubspec.yaml` first.

| Version | What changes for you |
|---|---|
| Freezed 2.x | `class X with _$X` (no keyword). `when`/`map` generated. A Freezed 2 example does not compile on 3. |
| Freezed 3.0 | Classes with factory constructors **must** be declared `sealed` or `abstract`. `when`/`map` removed. |
| Freezed 3.1+ | `when`/`map` restored, marked legacy. Prefer Dart 3 `switch` pattern matching. |
| Freezed 4.0 | `final` inside constructor parameters is no longer supported (Dart 3.13). Adds primary-constructor support. The `sealed`/`abstract` rule is unchanged. |

Source: pub.dev freezed README, changelog and migration guide, checked 2026-10-09 (latest
then: 4.0.2). Re-check before relying on a version-specific line.

## Required shape

```dart
import 'package:freezed_annotation/freezed_annotation.dart';

part 'task.freezed.dart';
part 'task.g.dart'; // only when the class has fromJson

@freezed
sealed class Task with _$Task {
  @JsonSerializable(explicitToJson: true) // only when it nests models/enums
  const factory Task({
    required String id,
    required String title,
    String? note,
    @Default(false) bool done,
    @Default(<String>[]) List<String> tags,
    @TimestampConverter() required DateTime createdAt,
    @NullableTimestampConverter() DateTime? completedAt,
  }) = _Task;

  const Task._(); // only when the class has custom getters or methods

  factory Task.fromJson(Map<String, dynamic> json) => _$TaskFromJson(json);
}
```

## Rules

1. **Class keyword (Freezed 3+).** `sealed class` is the default here: it works for one
   constructor and for unions, and allows exhaustive `switch`. `abstract class` is equally
   valid for a single-constructor model (it is what the Freezed README shows). Use what
   the codebase already uses; never plain `class X with _$X` (Freezed 2 syntax).
2. **Unions are always `sealed`.** More than one factory means `sealed class`, so a
   `switch` over the cases is exhaustive. Never add a `default:` / `_ =>` that silences
   exhaustiveness on your own sealed types.
3. **`const factory`** for the primary constructor (Freezed allows a non-const `factory`;
   use it only when a default value cannot be const).
4. **Redirect to the private class**: `= _Task;` is required.
5. **Named parameters only**, `required` for mandatory fields. Never positional.
6. **No `final` on constructor parameters.** Type and name only. (Freezed 4 rejects it.)
7. **`part` directives**: `.freezed.dart` always; `.g.dart` whenever there is `fromJson`.
8. **Every persisted entity has `fromJson`.** `toJson` is only generated when `fromJson`
   exists. Keep one `fromJson` map type across the codebase (`Map<String, dynamic>` or
   `Map<String, Object?>`; both appear in the Freezed docs).
9. **`const X._();`** (no parameters) only when you add a getter or method. Omit it on
   pure data classes.
10. **`@Default(value)`** for fields with a sensible default. It also adds
    `@JsonKey(defaultValue: ...)` for you, so a missing field in an old document gets the
    default instead of null.
    - Never `@Default(null)`: declare `Type?` instead.
    - Never `@Default(const [])`: write `@Default([])` or the typed `@Default(<T>[])`.
    - Lists and booleans with an obvious empty value get `@Default`, not `?`. A nullable
      list forces a null check at every call site.
11. **Trailing commas** on every parameter and collection literal.
12. **Never hand-edit** `*.freezed.dart` / `*.g.dart`. Never hand-roll `==`, `hashCode`
    or `copyWith` on a class that could be `@freezed`.

## Nested models need `explicitToJson`

Put `@JsonSerializable(explicitToJson: true)` on the factory constructor whenever the
model contains another Freezed class, an enum, or a list/map of those. Without it,
`toJson()` does not call `toJson()` on nested objects: raw Dart objects reach the
Firestore write and it breaks at runtime, not at compile time. A project may instead set
`explicit_to_json: true` globally in `build.yaml` (json_serializable option); check
before you add the annotation everywhere.

Nested sub-models need their own `fromJson`, and their own `DateTime` converters
(converters apply per field, not per tree).

## DateTime and Firestore Timestamps

Firestore returns `Timestamp`, not a `String`. A plain `DateTime` field makes the
generated `fromJson` call `DateTime.parse` and crash with
`type 'Timestamp' is not a subtype of type 'String'`; on write an unconverted `DateTime`
leaks into the map.

**Default strategy: converter annotations on every `DateTime` field.**

| Field | Annotation |
|---|---|
| `DateTime` | `@TimestampConverter()` |
| `DateTime?` | `@NullableTimestampConverter()` |

The converters live in `lib/data/helpers/` (check the exact file). They read `Timestamp`,
ISO-8601 `String` and millisecond `int`, and write `Timestamp`. Implementation:
[reference.md](reference.md#timestamp-converters). With converters, a repository read is
just `Entity.fromJson({...snap.data()!, 'id': snap.id})`.

**Server-owned timestamps.** `createdAt`/`updatedAt` written on create/update still get
`FieldValue.serverTimestamp()` in the repository write map (via the project's Firebase
helper), never `DateTime.now()`. The converter handles model serialization; the helper
supplies the server clock.

**Legacy alternative** (some codebases): plain `DateTime` fields plus a repository-side
walk (`convertTimestamps(data)` or per-field `timestampToDateTimeString`) before
`fromJson`. If the project uses that, follow it consistently:
- every read path runs the helper before `fromJson`; a bare `Entity.fromJson(doc.data()!)`
  is a latent crash;
- do not add `@TimestampConverter` to one model; mixing the two converts twice.
Migrating to converters is a deliberate project-wide change, not a drive-by.

**Tests:** seed fake Firestore with real `Timestamp` values. A fixture with an ISO string
passes while production throws.

## Enums

Enums serialize through Dart's default `.name`, which is camelCase:

```dart
enum TaskStatus { queued, running, succeeded, failed, cancelled }
// TaskStatus.queued <-> "queued"
```

- **No `@JsonValue`**, not even when it would produce the same string, and no
  `@JsonEnum(fieldRename: ...)`. One uniform rule means reviewers and tooling never need
  per-enum exceptions.
- A value that would need a leading digit or another invalid identifier is **renamed** to
  a valid one (`oneTo2L`, not `1to2L`), and the backend schema is updated to the same
  string.
- **Wire formats owned by something outside the app** (a third-party daemon, an external
  API): map them with an explicit two-way `JsonConverter` (`fromJson` and a symmetric
  `toJson`), add a round-trip test, and record the exception in the project's
  `CLAUDE.md`. Still never `@JsonValue`.
- **A persisted enum value is on-disk data.** Renaming or removing one is a data
  migration, not a refactor: existing documents keep the old string and `fromJson` throws
  on them. The same holds for persisted field names.
- Adding a value: the value, every `switch` case the analyzer then demands, and the
  localized labels in every locale (en, nl).
- Labels: keep the domain free of Flutter imports where possible (a presentation-layer
  extension). If the codebase puts `getLabel` on the enum, take `AppLocalizations`, not
  `BuildContext`, so it works in services, PDF builders and tests.

## Schema evolution

- **Never add a `required` field to an existing persisted model.** Old documents lack
  it and fail to deserialize. Use `Type?` or `@Default(...)`.
- Renaming a field is a data migration and a security-rules edit (rules see field names).
- When two naming conventions already coexist (e.g. `createdAt` vs `dateCreated`), use
  the majority one for new models and leave the legacy ones alone.
- Firestore field and collection names are camelCase and match the Dart field name.
  `@JsonKey(name: ...)` only when an external format forces a different key.
- Hide a field from JSON with `@JsonKey(includeFromJson: false, includeToJson: false)`.

## When to create a sub-model

Create a separate Freezed class only when the value has **several structured fields**,
is **reused** by several parents, or is a **list of structured objects**.

Stay flat for:
- a list of choices plus a free-text "other" (`@Default([]) List<Source> sources,` +
  `String? otherSource,`);
- a boolean plus an optional string;
- a single wrapped enum.

## Data that does not belong on the model

- **External API DTOs** are separate from domain entities. Model only the fields you
  consume, make uncertain ones nullable, tolerate unknown fields, and map to the domain
  entity at the repository boundary.
- **Loose payloads** (e.g. extracted fields from an AI call) may stay
  `Map<String, dynamic>` until the schema settles; then tighten to a typed model.
- **Firestore-specific types** that do not round-trip through JSON (e.g. a `VectorValue`
  embedding) stay out of the client model unless the client truly needs them; handle them
  in the repository or backend.
- **Money** is an integer in minor units (cents), never `double`.
- Non-primitive field types (`Color`, `GeoPoint`, ...) get a `JsonConverter` in
  `lib/data/helpers/`. Check what exists before writing a new one. Example:
  [reference.md](reference.md#other-converters).

## File organization

- Entities live in `lib/domain/<feature>/`, one entity per file, file name `snake_case`
  of the type. Related enums may share a `<feature>_enums.dart`.
- Never put domain entities in `lib/data/` or `lib/presentation/`.
- Domain models import no `dart:io` and no `package:flutter/material.dart`.

## Code generation

```bash
dart run build_runner build --delete-conflicting-outputs
```

- Prefix with `fvm` if the project pins Flutter with FVM.
- Always the **full** build. Never `--build-filter`: on a cold builder cache it writes
  only the filtered output and deletes the other generated files.
- Commit the generated `.freezed.dart` and `.g.dart` next to the source.

## Checklist

- [ ] Class keyword matches Freezed 3+ and the codebase (`sealed` for unions).
- [ ] `fromJson` present; `part` directives right.
- [ ] `explicitToJson` where it nests models or enums (or global `build.yaml` option).
- [ ] Every `DateTime` / `DateTime?` handled by the project's single timestamp strategy.
- [ ] No `@JsonValue` / `@JsonEnum`; external wire formats use a tested two-way converter.
- [ ] No new `required` field on an existing persisted model; no rename of persisted values.
- [ ] Full build_runner run; generated files committed.

## More

- Annotation reference, converter implementations, generated vs manual members:
  [reference.md](reference.md)
- Worked examples: [examples.md](examples.md)
- Related skills: `firebase-helper` (repository read/write side), `error-handling`,
  `constants-management`, `localization`, `firestore-security-patterns`.
