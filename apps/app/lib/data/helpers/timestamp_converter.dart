import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:json_annotation/json_annotation.dart';

/// Firestore `Timestamp` <-> `DateTime`; also reads ISO-8601 strings and epoch milliseconds from fixtures.
class TimestampConverter implements JsonConverter<DateTime, Object> {
  const TimestampConverter();

  @override
  DateTime fromJson(Object json) {
    if (json is Timestamp) return json.toDate();
    if (json is String) return DateTime.parse(json);
    if (json is int) return DateTime.fromMillisecondsSinceEpoch(json);
    throw ArgumentError('Unsupported timestamp source: ${json.runtimeType}');
  }

  @override
  Object toJson(DateTime dateTime) => Timestamp.fromDate(dateTime);
}

class NullableTimestampConverter implements JsonConverter<DateTime?, Object?> {
  const NullableTimestampConverter();

  @override
  DateTime? fromJson(Object? json) => json == null ? null : const TimestampConverter().fromJson(json);

  @override
  Object? toJson(DateTime? dateTime) => dateTime == null ? null : const TimestampConverter().toJson(dateTime);
}
