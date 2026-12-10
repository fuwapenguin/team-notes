import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:team_notes/data/helpers/timestamp_converter.dart';

void main() {
  final moment = DateTime.utc(2026, 3, 14, 9, 30);

  group('TimestampConverter', () {
    const converter = TimestampConverter();

    test('reads a Firestore Timestamp, an ISO string and epoch milliseconds', () {
      expect(converter.fromJson(Timestamp.fromDate(moment)).isAtSameMomentAs(moment), isTrue);
      expect(converter.fromJson(moment.toIso8601String()).isAtSameMomentAs(moment), isTrue);
      expect(converter.fromJson(moment.millisecondsSinceEpoch).isAtSameMomentAs(moment), isTrue);
    });

    test('writes a Timestamp', () {
      expect(converter.toJson(moment), Timestamp.fromDate(moment));
    });

    test('refuses an unsupported shape', () {
      expect(() => converter.fromJson(true), throwsArgumentError);
    });
  });

  group('NullableTimestampConverter', () {
    const converter = NullableTimestampConverter();

    test('keeps null in both directions', () {
      expect(converter.fromJson(null), isNull);
      expect(converter.toJson(null), isNull);
    });

    test('converts a value like the non-null converter', () {
      expect(converter.fromJson(Timestamp.fromDate(moment))!.isAtSameMomentAs(moment), isTrue);
      expect(converter.toJson(moment), Timestamp.fromDate(moment));
    });
  });
}
