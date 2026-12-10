import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:team_notes/domain/team/team.dart';

import '../helpers/fixtures.dart';

void main() {
  group('Team.fromJson', () {
    test('reads roles as enums and the server timestamp', () {
      final created = DateTime.utc(2026, 1, 2);
      final team = Team.fromJson({
        'id': 't1',
        'name': 'Ops',
        'ownerId': ownerId,
        'memberIds': [ownerId, viewerId],
        'roles': {ownerId: 'owner', viewerId: 'viewer'},
        'createdAt': Timestamp.fromDate(created),
      });
      expect(team.roles, {ownerId: TeamRole.owner, viewerId: TeamRole.viewer});
      expect(team.createdAt!.isAtSameMomentAs(created), isTrue);
    });
  });

  group('TeamPermissions', () {
    final team = buildTeam();

    test('roleOf is null for someone outside the team', () {
      expect(team.roleOf(userId: outsiderId), isNull);
      expect(team.roleOf(userId: viewerId), TeamRole.viewer);
    });

    test('only the owner and editors write notes', () {
      expect(team.canWriteNotes(userId: ownerId), isTrue);
      expect(team.canWriteNotes(userId: editorId), isTrue);
      expect(team.canWriteNotes(userId: viewerId), isFalse);
      expect(team.canWriteNotes(userId: outsiderId), isFalse);
    });

    test('the owner deletes any note, an editor only their own, a viewer none', () {
      final editorsNote = buildNote(authorId: editorId);
      final ownersNote = buildNote(authorId: ownerId);
      expect(team.canDeleteNote(userId: ownerId, note: editorsNote), isTrue);
      expect(team.canDeleteNote(userId: editorId, note: editorsNote), isTrue);
      expect(team.canDeleteNote(userId: editorId, note: ownersNote), isFalse);
      expect(
        team.canDeleteNote(
          userId: viewerId,
          note: buildNote(authorId: viewerId),
        ),
        isFalse,
      );
    });

    test('only the owner manages members', () {
      expect(team.canManageMembers(userId: ownerId), isTrue);
      expect(team.canManageMembers(userId: editorId), isFalse);
    });

    test('ownerId alone is not ownership without the owner role', () {
      final broken = buildTeam(roles: const {ownerId: TeamRole.editor});
      expect(broken.isOwner(userId: ownerId), isFalse);
    });

    test('the owner removes others, a member removes only themself, nobody removes the owner', () {
      expect(team.canRemoveMember(userId: ownerId, memberId: viewerId), isTrue);
      expect(team.canRemoveMember(userId: viewerId, memberId: viewerId), isTrue);
      expect(team.canRemoveMember(userId: editorId, memberId: viewerId), isFalse);
      expect(team.canRemoveMember(userId: ownerId, memberId: ownerId), isFalse);
      expect(team.canRemoveMember(userId: ownerId, memberId: outsiderId), isFalse);
    });
  });
}
