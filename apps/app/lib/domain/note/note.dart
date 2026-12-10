import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:team_notes/data/helpers/timestamp_converter.dart';

part 'note.freezed.dart';
part 'note.g.dart';

@freezed
sealed class Note with _$Note {
  const factory Note({
    required String id,
    required String teamId,
    required String title,
    @Default('') String body,
    required String authorId,
    required String updatedBy,
    @NullableTimestampConverter() DateTime? createdAt,
    @NullableTimestampConverter() DateTime? updatedAt,
  }) = _Note;

  factory Note.fromJson(Map<String, dynamic> json) => _$NoteFromJson(json);
}

abstract final class NoteLimits {
  static const int titleMaxLength = 200;
  static const int bodyMaxLength = 10000;
}
