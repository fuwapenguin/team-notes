// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'note.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Note _$NoteFromJson(Map<String, dynamic> json) => _Note(
  id: json['id'] as String,
  teamId: json['teamId'] as String,
  title: json['title'] as String,
  body: json['body'] as String? ?? '',
  authorId: json['authorId'] as String,
  updatedBy: json['updatedBy'] as String,
  createdAt: const NullableTimestampConverter().fromJson(json['createdAt']),
  updatedAt: const NullableTimestampConverter().fromJson(json['updatedAt']),
);

Map<String, dynamic> _$NoteToJson(_Note instance) => <String, dynamic>{
  'id': instance.id,
  'teamId': instance.teamId,
  'title': instance.title,
  'body': instance.body,
  'authorId': instance.authorId,
  'updatedBy': instance.updatedBy,
  'createdAt': const NullableTimestampConverter().toJson(instance.createdAt),
  'updatedAt': const NullableTimestampConverter().toJson(instance.updatedAt),
};
