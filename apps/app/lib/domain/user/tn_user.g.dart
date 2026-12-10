// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'tn_user.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_TnUser _$TnUserFromJson(Map<String, dynamic> json) => _TnUser(
  id: json['id'] as String,
  displayName: json['displayName'] as String,
  email: json['email'] as String,
  createdAt: const NullableTimestampConverter().fromJson(json['createdAt']),
);

Map<String, dynamic> _$TnUserToJson(_TnUser instance) => <String, dynamic>{
  'id': instance.id,
  'displayName': instance.displayName,
  'email': instance.email,
  'createdAt': const NullableTimestampConverter().toJson(instance.createdAt),
};
