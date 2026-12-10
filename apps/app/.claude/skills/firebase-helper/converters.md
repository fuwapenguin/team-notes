# Converters — reference implementation

Place in `lib/data/helpers/` and unit-test each branch.

## Timestamp

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:json_annotation/json_annotation.dart';

class TimestampConverter implements JsonConverter<DateTime, Object?> {
  const TimestampConverter();

  @override
  DateTime fromJson(Object? json) {
    if (json is Timestamp) return json.toDate();
    if (json is DateTime) return json;
    if (json is String) return DateTime.parse(json);
    throw FormatException('Cannot convert $json to DateTime');
  }

  @override
  Object? toJson(DateTime object) => Timestamp.fromDate(object);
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

A field written with `FieldValue.serverTimestamp()` reads back as `null` until the server resolves it. If that field is non-nullable on the model, either read with `ServerTimestampBehavior.estimate` or make it nullable.

## GeoPoint

```dart
class GeoPointConverter implements JsonConverter<GeoPoint, Object?> {
  const GeoPointConverter();

  @override
  GeoPoint fromJson(Object? json) {
    if (json is GeoPoint) return json;
    if (json is Map) {
      return GeoPoint(
        (json['latitude'] as num).toDouble(),
        (json['longitude'] as num).toDouble(),
      );
    }
    throw FormatException('Cannot convert $json to GeoPoint');
  }

  @override
  Object? toJson(GeoPoint object) => object;
}
```

Proximity search stores a vector next to the `GeoPoint`:

```dart
await docRef.set({
  ...data,
  'location': GeoPoint(lat, lng),               // display and range queries
  'locationVector': FieldValue.vector([lat, lng]), // findNearest
});
```

Vector search needs its own vector index; check how this project creates it (gcloud script or index config) before adding one.

## Error mapper shape

```dart
abstract final class FirebaseHelper {
  static FieldValue serverTimeStamp() => FieldValue.serverTimestamp();

  static AppException getExceptionFromErrorCode({
    required String code,
    required Object? details,
  }) {
    final backendCode = details is Map ? details['code'] as String? : null;
    if (backendCode != null) return _fromBackendCode(backendCode);

    return switch (code) {
      'permission-denied' => const PermissionDeniedException(),
      'not-found' => const NotFoundException(),
      'already-exists' => const AlreadyExistsException(),
      'unavailable' => const NetworkException(),
      'deadline-exceeded' => const TimeoutException(),
      'resource-exhausted' => const RateLimitedException(),
      'invalid-argument' => const InvalidInputException(),
      'unauthenticated' => const SessionExpiredException(),
      'user-not-found' ||
      'auth/user-not-found' ||
      'firebase_auth/user-not-found' ||
      'ERROR_USER_NOT_FOUND' => const UserNotFoundException(),
      _ => const UnknownException(),
    };
  }

  static AppException _fromBackendCode(String code) => switch (code) {
        // 'TN_...' codes from the backend constants file
        _ => const UnknownException(),
      };
}
```

Exception class names are illustrative; use the project's domain exception hierarchy.
