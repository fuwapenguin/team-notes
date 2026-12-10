import 'package:team_notes/domain/user/tn_user.dart';

abstract class UserRepository {
  Stream<TnUser?> watchUser({required String userId});

  Future<void> createUser({required String userId, required String displayName, required String email});
}
