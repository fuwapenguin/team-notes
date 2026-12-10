import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:team_notes/data/helpers/timestamp_converter.dart';

part 'tn_user.freezed.dart';
part 'tn_user.g.dart';

@freezed
sealed class TnUser with _$TnUser {
  const factory TnUser({
    required String id,
    required String displayName,
    required String email,
    // Null until the server timestamp of a fresh sign-up arrives.
    @NullableTimestampConverter() DateTime? createdAt,
  }) = _TnUser;

  factory TnUser.fromJson(Map<String, dynamic> json) => _$TnUserFromJson(json);
}

/// Server limits, mirrored so the form stops before the rules refuse.
abstract final class UserLimits {
  static const int displayNameMaxLength = 80;
  static const int passwordMinLength = 6;
}
