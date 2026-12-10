import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/domain/exceptions/team_exceptions.dart';
import 'package:team_notes/domain/team/team.dart';

/// The error is checked before the value: a retrying stream keeps the last team, stale for a removed member.
bool isTeamGone({required AsyncValue<Team?> team, required String? userId}) {
  if (team.error is PermissionDeniedException || team.error is TeamNotFoundException) return true;
  if (!team.hasValue) return false;
  final current = team.value;
  return current == null || userId == null || current.roleOf(userId: userId) == null;
}
