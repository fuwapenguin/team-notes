# Freezed model examples

Neutral templates. Replace `your_app` with the package name from `pubspec.yaml` and check
the real helper paths before copying imports.

## 1. Simple entity

`lib/domain/notes/note.dart`

```dart
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:your_app/data/helpers/timestamp_converter.dart';

part 'note.freezed.dart';
part 'note.g.dart';

@freezed
sealed class Note with _$Note {
  const factory Note({
    required String id,
    required String body,
    @TimestampConverter() required DateTime createdAt,
  }) = _Note;

  factory Note.fromJson(Map<String, dynamic> json) => _$NoteFromJson(json);
}
```

- No `explicitToJson`: all fields are primitives.
- No `const Note._();`: no getters or methods.

## 2. Entity with nested models and an enum

`lib/domain/tasks/task.dart`

```dart
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:your_app/data/helpers/timestamp_converter.dart';
import 'package:your_app/domain/tasks/task_enums.dart';
import 'package:your_app/domain/tasks/task_step.dart';

part 'task.freezed.dart';
part 'task.g.dart';

@freezed
sealed class Task with _$Task {
  @JsonSerializable(explicitToJson: true)
  const factory Task({
    required String id,
    required String projectId,
    required TaskStatus status,
    @Default(<TaskStep>[]) List<TaskStep> steps,
    String? errorCode,
    @TimestampConverter() required DateTime createdAt,
    @TimestampConverter() required DateTime updatedAt,
    @NullableTimestampConverter() DateTime? completedAt,
  }) = _Task;

  factory Task.fromJson(Map<String, dynamic> json) => _$TaskFromJson(json);
}
```

- `explicitToJson` is required: nested `TaskStep` list and the `TaskStatus` enum.
- `TaskStep` is its own Freezed class with its own `fromJson` and its own converters.

## 3. Defaults, lists and the "known + other" pattern

```dart
@freezed
sealed class Contact with _$Contact {
  @JsonSerializable(explicitToJson: true)
  const factory Contact({
    required String id,
    required String name,
    String? email,

    ContactStage? stage,
    @Default(<ContactSource>[]) List<ContactSource> sources,
    String? otherSource,

    @Default(false) bool marketingOptIn,
    @NullableTimestampConverter() DateTime? consentGivenAt,

    @TimestampConverter() required DateTime createdAt,
    @TimestampConverter() required DateTime updatedAt,
  }) = _Contact;

  const Contact._();

  bool get hasConsent => consentGivenAt != null;

  factory Contact.fromJson(Map<String, dynamic> json) => _$ContactFromJson(json);
}
```

- `@Default(false)` for the bool, `@Default(<T>[])` for the list: never nullable.
- `sources` + `otherSource` stay flat; no sub-model.
- `const Contact._();` because of the `hasConsent` getter.

## 4. Enum file grouped by feature

`lib/domain/tasks/task_enums.dart`

```dart
enum TaskStatus { queued, running, succeeded, failed, cancelled }

enum TaskStepKind { llmCall, webSearch, fileWrite, http, manual }

// A wire value like "1to2L" is not a valid identifier: rename the value and
// update the backend schema to the same string. No @JsonValue.
enum VolumeBand { lessThan1L, oneTo2L, moreThan2L }
```

## 5. Union with exhaustive switch

```dart
@freezed
sealed class PaymentResult with _$PaymentResult {
  const factory PaymentResult.succeeded({required String receiptId}) = PaymentSucceeded;
  const factory PaymentResult.declined({required String reasonCode}) = PaymentDeclined;
  const factory PaymentResult.pending() = PaymentPending;

  factory PaymentResult.fromJson(Map<String, dynamic> json) =>
      _$PaymentResultFromJson(json);
}

String label(PaymentResult r, AppLocalizations loc) => switch (r) {
      PaymentSucceeded() => loc.paymentSucceeded,
      PaymentDeclined(:final reasonCode) => loc.paymentDeclined(reasonCode),
      PaymentPending() => loc.paymentPending,
    };
```

- No `_ =>` arm: adding a case must break the build until every switch handles it.
- If persisted, the JSON carries a `runtimeType` discriminator by default; see
  `unionKey` in reference.md.

## 6. Repository read with converters

```dart
Task _fromSnapshot(DocumentSnapshot<Map<String, dynamic>> snap) =>
    Task.fromJson({...snap.data()!, 'id': snap.id});
```

Write side: build the map from `toJson()` and replace `createdAt`/`updatedAt` with the
server timestamp sentinel from the project's Firebase helper.
