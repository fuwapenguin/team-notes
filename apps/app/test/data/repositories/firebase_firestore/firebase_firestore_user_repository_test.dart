import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:team_notes/data/repositories/firebase_firestore/firebase_firestore_user_repository.dart';
import 'package:team_notes/domain/constants/database_constants.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';

import '../../../helpers/silence_debug_print.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late FirebaseFirestoreUserRepository repository;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    repository = FirebaseFirestoreUserRepository(firestore: firestore);
  });

  test('createUser writes displayName, email and a server createdAt', () async {
    await repository.createUser(userId: 'u1', displayName: 'Ada', email: 'ada@example.com');
    final data = (await firestore.collection(DatabaseConstants.usersCollection).doc('u1').get()).data()!;
    expect(data.keys.toSet(), {'displayName', 'email', 'createdAt'});
    expect(data['createdAt'], isA<Timestamp>());
  });

  test('watchUser emits the profile, or null when there is none', () async {
    expect(await repository.watchUser(userId: 'nobody').first, isNull);

    await repository.createUser(userId: 'u1', displayName: 'Ada', email: 'ada@example.com');
    final user = await repository.watchUser(userId: 'u1').first;
    expect(user?.id, 'u1');
    expect(user?.displayName, 'Ada');
  });

  group('failures', () {
    silenceDebugPrint();

    test('createUser maps an unavailable backend', () async {
      whenCalling(Invocation.method(#set, null))
          .on(firestore.collection(DatabaseConstants.usersCollection).doc('u1'))
          .thenThrow(FirebaseException(plugin: 'firestore', code: 'unavailable'));
      await expectLater(repository.createUser(userId: 'u1', displayName: 'Ada', email: 'a@example.com'), throwsA(isA<NetworkUnavailableException>()));
    });

    test('watchUser turns a malformed profile into UnexpectedException', () async {
      await firestore.collection(DatabaseConstants.usersCollection).doc('u1').set({'email': 'a@example.com'});
      await expectLater(repository.watchUser(userId: 'u1'), emitsError(isA<UnexpectedException>()));
    });
  });
}
