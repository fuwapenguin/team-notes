# Freezed annotation reference

Written for Freezed 3.x + json_serializable 6.x (see the version table in SKILL.md).
Always check the project's own helpers in `lib/data/helpers/` before writing new ones.

## Class level

| Annotation / form | Purpose |
|---|---|
| `@freezed` | Generates `copyWith`, `==`, `hashCode`, `toString` and pattern-matching support. |
| `sealed class X with _$X` | Freezed 3+ keyword. Required for unions; default for single models here. |
| `abstract class X with _$X` | Freezed 3+ keyword. Valid for a single-constructor model. |
| `class X with _$X` | Freezed 2 only. Does not compile on Freezed 3+ when using factory constructors. |
| `@Freezed(copyWith: false)` | Skip `copyWith`. Rare. |
| `@Freezed(equal: false)` | Skip `==` / `hashCode`. Rare. |
| `@Freezed(unionKey: 'type')` | Rename the JSON discriminator of a union (default key: `runtimeType`). |
| `@FreezedUnionValue('x')` | Rename one union case's discriminator value. |

Union `fromJson` reads a `runtimeType` string by default to pick the case. If a union is
persisted, that key is part of the stored data: choose `unionKey` and the case values
deliberately, and treat renames as a migration.

## Constructor level

### `@JsonSerializable(explicitToJson: true)`

Needed on the factory when the class contains any of:
- another Freezed class;
- an enum;
- a list or map of enums or Freezed classes.

Without it `toJson()` leaves nested objects as Dart objects and the Firestore write breaks.

Project-wide alternative (json_serializable builder option), if the project prefers it:

```yaml
targets:
  $default:
    builders:
      json_serializable:
        options:
          explicit_to_json: true
```

### `const X._();`

A private constructor with no parameters. Required for any custom getter or method, and
only then.

```dart
@freezed
sealed class Project with _$Project {
  @JsonSerializable(explicitToJson: true)
  const factory Project({
    required String id,
    Palette? palette,
  }) = _Project;

  const Project._();

  bool get hasPalette => palette != null;

  factory Project.fromJson(Map<String, dynamic> json) => _$ProjectFromJson(json);
}
```

## Field level

| Annotation | Use |
|---|---|
| `@Default(value)` | Default for an optional field; also adds `@JsonKey(defaultValue: ...)`. Never `@Default(null)`, never `@Default(const [])`. |
| `@JsonKey(name: 'x')` | Only when an external format forces a key different from the Dart name. |
| `@JsonKey(includeFromJson: false, includeToJson: false)` | Exclude a field from JSON entirely. |
| `@JsonKey(includeFromJson: false)` | Computed / derived field not read from JSON. |
| `@JsonKey(includeToJson: false)` | Client-only field never written. |
| `@TimestampConverter()` | `DateTime` <-> Firestore `Timestamp`. |
| `@NullableTimestampConverter()` | `DateTime?` <-> Firestore `Timestamp`. |

Banned: `@JsonValue(...)` on enum values, `@JsonEnum(fieldRename: ...)`.

## What Freezed generates

Given `@freezed sealed class User with _$User { const factory User({...}) = _User; }`:
- `copyWith(...)`
- value `==` / `hashCode`
- `toString()`
- `toJson()`, only when `fromJson` is declared
- pattern matching: `switch (user) { User(:final name) => ... }`
- `when` / `map`: removed in 3.0, back in 3.1 as legacy. Prefer `switch`.

## What you add by hand

- `factory X.fromJson(Map<String, dynamic> json) => _$XFromJson(json);`
- `const X._();` when adding getters or methods.

## Timestamp converters

Place in `lib/data/helpers/timestamp_converter.dart` (or wherever the project keeps them).

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:json_annotation/json_annotation.dart';

class TimestampConverter implements JsonConverter<DateTime, Object> {
  const TimestampConverter();

  @override
  DateTime fromJson(Object json) {
    if (json is Timestamp) return json.toDate();
    if (json is DateTime) return json;
    if (json is String) return DateTime.parse(json);
    if (json is int) return DateTime.fromMillisecondsSinceEpoch(json);
    throw ArgumentError('Cannot convert ${json.runtimeType} to DateTime');
  }

  @override
  Object toJson(DateTime object) => Timestamp.fromDate(object);
}

class NullableTimestampConverter implements JsonConverter<DateTime?, Object?> {
  const NullableTimestampConverter();

  @override
  DateTime? fromJson(Object? json) =>
      json == null ? null : const TimestampConverter().fromJson(json);

  @override
  Object? toJson(DateTime? object) =>
      object == null ? null : Timestamp.fromDate(object);
}
```

Accepting `String` and `int` keeps test JSON and older documents readable; writing
`Timestamp` keeps Firestore queries and ordering correct.

## Other converters

Colour stored as a hex string (`#RRGGBB` or `#AARRGGBB`):

```dart
class ColorConverter implements JsonConverter<Color, String> {
  const ColorConverter();

  @override
  Color fromJson(String json) {
    var hex = json.replaceAll('#', '');
    if (hex.length == 6) hex = 'FF$hex';
    return Color(int.parse(hex, radix: 16));
  }

  @override
  String toJson(Color object) => object.toHexString(); // project's hex extension
}
```

`toHexString()` is a project extension, not a Flutter API: check what the project has
before copying. Use: `@ColorConverter() required Color color,`.

The same pattern covers `GeoPoint`, `Offset`, `Duration`, etc. Converters on a field
apply only to that field.

## Common mistakes

1. Missing `explicitToJson` on a nesting model: silent broken write at runtime.
2. Any `@JsonValue`, even one matching `.name`.
3. `final` on constructor parameters.
4. Positional parameters.
5. Nullable list/bool where `@Default` belongs.
6. `const X._();` without any getter or method.
7. A Firestore-bound `DateTime` without the project's timestamp handling.
8. A new `required` field on an existing persisted model.
9. Renaming a persisted enum value or field without a migration.
10. Editing generated files, or forgetting to run build_runner.
11. `--build-filter` instead of the full build.
12. Freezed 2 syntax (`class X with _$X`) on Freezed 3+.
