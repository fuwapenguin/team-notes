// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'team.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Team _$TeamFromJson(Map<String, dynamic> json) => _Team(
  id: json['id'] as String,
  name: json['name'] as String,
  ownerId: json['ownerId'] as String,
  memberIds: (json['memberIds'] as List<dynamic>)
      .map((e) => e as String)
      .toList(),
  roles: (json['roles'] as Map<String, dynamic>).map(
    (k, e) => MapEntry(k, $enumDecode(_$TeamRoleEnumMap, e)),
  ),
  createdAt: const NullableTimestampConverter().fromJson(json['createdAt']),
);

Map<String, dynamic> _$TeamToJson(_Team instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'ownerId': instance.ownerId,
  'memberIds': instance.memberIds,
  'roles': instance.roles.map((k, e) => MapEntry(k, _$TeamRoleEnumMap[e]!)),
  'createdAt': const NullableTimestampConverter().toJson(instance.createdAt),
};

const _$TeamRoleEnumMap = {
  TeamRole.owner: 'owner',
  TeamRole.editor: 'editor',
  TeamRole.viewer: 'viewer',
};
