// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'tn_user.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$TnUser {

 String get id; String get displayName; String get email;@NullableTimestampConverter() DateTime? get createdAt;
/// Create a copy of TnUser
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TnUserCopyWith<TnUser> get copyWith => _$TnUserCopyWithImpl<TnUser>(this as TnUser, _$identity);

  /// Serializes this TnUser to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as TnUser;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TnUser&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName)&&(identical(other.email, _this.email) || other.email == _this.email)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as TnUser;
  return Object.hash(runtimeType,_this.id,_this.displayName,_this.email,_this.createdAt);
}

@override
String toString() {
  final _this = this as TnUser;
  return 'TnUser(id: ${_this.id}, displayName: ${_this.displayName}, email: ${_this.email}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $TnUserCopyWith<$Res>  {
  factory $TnUserCopyWith(TnUser value, $Res Function(TnUser) _then) = _$TnUserCopyWithImpl;
@useResult
$Res call({
 String id, String displayName, String email,@NullableTimestampConverter() DateTime? createdAt
});




}
/// @nodoc
class _$TnUserCopyWithImpl<$Res>
    implements $TnUserCopyWith<$Res> {
  _$TnUserCopyWithImpl(this._self, this._then);

  final TnUser _self;
  final $Res Function(TnUser) _then;

/// Create a copy of TnUser
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? displayName = null,Object? email = null,Object? createdAt = freezed,}) {
  return _then(TnUser(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,email: null == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [TnUser].
extension TnUserPatterns on TnUser {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TnUser value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TnUser() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TnUser value)  $default,){
final _that = this;
switch (_that) {
case _TnUser():
return $default(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TnUser value)?  $default,){
final _that = this;
switch (_that) {
case _TnUser() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String displayName,  String email, @NullableTimestampConverter()  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TnUser() when $default != null:
return $default(_that.id,_that.displayName,_that.email,_that.createdAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String displayName,  String email, @NullableTimestampConverter()  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _TnUser():
return $default(_that.id,_that.displayName,_that.email,_that.createdAt);}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String displayName,  String email, @NullableTimestampConverter()  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _TnUser() when $default != null:
return $default(_that.id,_that.displayName,_that.email,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _TnUser implements TnUser {
  const _TnUser({required this.id, required this.displayName, required this.email, @NullableTimestampConverter() this.createdAt});
  factory _TnUser.fromJson(Map<String, dynamic> json) => _$TnUserFromJson(json);

@override final  String id;
@override final  String displayName;
@override final  String email;
@override@NullableTimestampConverter() final  DateTime? createdAt;

/// Create a copy of TnUser
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TnUserCopyWith<_TnUser> get copyWith => __$TnUserCopyWithImpl<_TnUser>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$TnUserToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TnUser&&(identical(other.id, id) || other.id == id)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.email, email) || other.email == email)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,displayName,email,createdAt);
}

@override
String toString() {
    return 'TnUser(id: $id, displayName: $displayName, email: $email, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$TnUserCopyWith<$Res> implements $TnUserCopyWith<$Res> {
  factory _$TnUserCopyWith(_TnUser value, $Res Function(_TnUser) _then) = __$TnUserCopyWithImpl;
@override @useResult
$Res call({
 String id, String displayName, String email,@NullableTimestampConverter() DateTime? createdAt
});




}
/// @nodoc
class __$TnUserCopyWithImpl<$Res>
    implements _$TnUserCopyWith<$Res> {
  __$TnUserCopyWithImpl(this._self, this._then);

  final _TnUser _self;
  final $Res Function(_TnUser) _then;

/// Create a copy of TnUser
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? displayName = null,Object? email = null,Object? createdAt = freezed,}) {
  return _then(_TnUser(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,email: null == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
