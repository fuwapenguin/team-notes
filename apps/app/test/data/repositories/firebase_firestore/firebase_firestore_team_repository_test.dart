import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:team_notes/data/firebase/firebase_firestore_provider.dart';
import 'package:team_notes/data/repositories/firebase_firestore/firebase_firestore_team_repository.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/services/analytics/error_report_classifier.dart';
import 'package:team_notes/data/services/analytics/error_reporting_service.dart';
import 'package:team_notes/domain/constants/backend_errors.dart';
import 'package:team_notes/domain/constants/database_constants.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/exceptions/team_exceptions.dart';
import 'package:team_notes/domain/team/team.dart';

import '../../../helpers/fixtures.dart';
import '../../../helpers/mocks.dart';
import '../../../helpers/recording_crash_reporter.dart';
import '../../../helpers/silence_debug_print.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late FirebaseFirestoreTeamRepository repository;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    repository = FirebaseFirestoreTeamRepository(firestore: firestore);
  });

  test('createTeam writes exactly the contract fields with the creator as owner', () async {
    final id = await repository.createTeam(name: 'Ops', ownerId: ownerId);
    final data = (await firestore.collection(DatabaseConstants.teamsCollection).doc(id).get()).data()!;

    expect(data.keys.toSet(), {'name', 'ownerId', 'memberIds', 'roles', 'createdAt'});
    expect(data['name'], 'Ops');
    expect(data['ownerId'], ownerId);
    expect(data['memberIds'], [ownerId]);
    expect(data['roles'], {ownerId: 'owner'});
    expect(data['createdAt'], isA<Timestamp>());
  });

  test('watchTeams returns only teams the user is in, sorted by name', () async {
    await repository.createTeam(name: 'zeta', ownerId: ownerId);
    await repository.createTeam(name: 'Alpha', ownerId: ownerId);
    await repository.createTeam(name: 'Other', ownerId: outsiderId);

    final teams = await repository.watchTeams(userId: ownerId).first;
    expect(teams.map((team) => team.name), ['Alpha', 'zeta']);
  });

  group('malformed data', () {
    silenceDebugPrint();

    test('watchTeams skips a malformed team instead of failing the list', () async {
      await repository.createTeam(name: 'Good', ownerId: ownerId);
      await firestore.collection(DatabaseConstants.teamsCollection).add({
        'name': 'Broken',
        'memberIds': [ownerId],
      });

      final teams = await repository.watchTeams(userId: ownerId).first;
      expect(teams.map((team) => team.name), ['Good']);
    });
  });

  test('watchTeam emits the team, then null once it is deleted', () async {
    final id = await repository.createTeam(name: 'Ops', ownerId: ownerId);
    final emitted = expectLater(
      repository.watchTeam(teamId: id),
      emitsInOrder([isA<Team>().having((t) => t.roleOf(userId: ownerId), 'owner role', TeamRole.owner), isNull]),
    );
    await pumpEventQueue();
    await firestore.collection(DatabaseConstants.teamsCollection).doc(id).delete();
    await emitted;
  });

  test('the provider builds the repository on the injected Firestore', () async {
    final container = ProviderContainer(overrides: [firebaseFirestoreProvider.overrideWithValue(firestore)]);
    addTearDown(container.dispose);

    final id = await container.read(teamRepositoryProvider).createTeam(name: 'Wired', ownerId: ownerId);
    expect((await firestore.collection(DatabaseConstants.teamsCollection).doc(id).get()).exists, isTrue);
  });

  test('renameTeam changes only the name', () async {
    final id = await repository.createTeam(name: 'Ops', ownerId: ownerId);
    final before = (await firestore.collection(DatabaseConstants.teamsCollection).doc(id).get()).data()!;

    await repository.renameTeam(teamId: id, name: 'Ops crew');

    final after = (await firestore.collection(DatabaseConstants.teamsCollection).doc(id).get()).data()!;
    expect(after['name'], 'Ops crew');
    expect({...after}..remove('name'), {...before}..remove('name'));
  });

  test('deleteTeam removes the team document', () async {
    final id = await repository.createTeam(name: 'Ops', ownerId: ownerId);
    await repository.deleteTeam(teamId: id);
    expect((await firestore.collection(DatabaseConstants.teamsCollection).doc(id).get()).exists, isFalse);
  });

  group('refused writes', () {
    silenceDebugPrint();

    DocumentReference<Map<String, dynamic>> teamDoc() => firestore.collection(DatabaseConstants.teamsCollection).doc(teamId);

    test('a refused delete maps to PermissionDeniedException', () async {
      whenCalling(Invocation.method(#delete, null)).on(teamDoc()).thenThrow(FirebaseException(plugin: 'firestore', code: 'permission-denied'));
      await expectLater(repository.deleteTeam(teamId: teamId), throwsA(isA<PermissionDeniedException>()));
    });

    test('renaming a missing team maps to TeamNotFoundException', () async {
      await expectLater(repository.renameTeam(teamId: 'missing', name: 'X'), throwsA(isA<TeamNotFoundException>()));
    });

    test('a non-Firebase failure becomes UnexpectedException', () async {
      whenCalling(Invocation.method(#update, null)).on(teamDoc()).thenThrow(Exception('disk full'));
      await expectLater(repository.renameTeam(teamId: teamId, name: 'X'), throwsA(isA<UnexpectedException>()));
    });
  });
  group('a refused team listener', () {
    silenceDebugPrint();
    late RecordingCrashReporter reporter;

    Stream<Team?> watchRefused({required String code}) {
      reporter = RecordingCrashReporter();
      final firestore = MockFirebaseFirestore();
      final teams = MockCollectionReference();
      final doc = MockDocumentReference();
      when(firestore.collection(DatabaseConstants.teamsCollection)).thenReturn(teams);
      when(teams.doc(teamId)).thenReturn(doc);
      when(doc.snapshots()).thenAnswer((_) => Stream.error(FirebaseException(plugin: 'cloud_firestore', code: code)));
      return FirebaseFirestoreTeamRepository(
        firestore: firestore,
        errorReporter: ErrorReportingService(crashReporter: reporter),
      ).watchTeam(teamId: teamId);
    }

    test('permission-denied reads as gone and is not reported', () async {
      await expectLater(watchRefused(code: BackendErrors.firebasePermissionDenied), emitsInOrder([isNull, emitsDone]));
      expect(reporter.reports, isEmpty);
    });

    test('another code still fails the stream and is reported', () async {
      await expectLater(watchRefused(code: ErrorReportClassifier.contentionCodes.first), emitsError(isA<UnexpectedException>()));
      expect(reporter.reports.map((report) => report.reason), ['watchTeam']);
    });
  });
}
