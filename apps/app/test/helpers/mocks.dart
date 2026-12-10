import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:mockito/annotations.dart';
import 'package:team_notes/data/services/account/tn_account_service.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/member/tn_member_service.dart';
import 'package:team_notes/data/services/note/tn_note_service.dart';
import 'package:team_notes/data/services/team/tn_team_service.dart';
import 'package:team_notes/domain/repository_interfaces/account_functions_repository.dart';
import 'package:team_notes/domain/repository_interfaces/auth_repository.dart';
import 'package:team_notes/domain/repository_interfaces/member_functions_repository.dart';
import 'package:team_notes/domain/repository_interfaces/note_repository.dart';
import 'package:team_notes/domain/repository_interfaces/team_repository.dart';
import 'package:team_notes/domain/repository_interfaces/user_repository.dart';

@GenerateNiceMocks([
  MockSpec<AuthRepository>(),
  MockSpec<UserRepository>(),
  MockSpec<TeamRepository>(),
  MockSpec<NoteRepository>(),
  MockSpec<MemberFunctionsRepository>(),
  MockSpec<AccountFunctionsRepository>(),
  MockSpec<TnAuthService>(),
  MockSpec<TnTeamService>(),
  MockSpec<TnNoteService>(),
  MockSpec<TnMemberService>(),
  MockSpec<TnAccountService>(),
  MockSpec<FirebaseFunctions>(),
  MockSpec<HttpsCallable>(),
  MockSpec<HttpsCallableResult<Object?>>(),
  MockSpec<FirebaseFirestore>(),
  MockSpec<CollectionReference<Map<String, dynamic>>>(),
  MockSpec<DocumentReference<Map<String, dynamic>>>(),
  MockSpec<Query<Map<String, dynamic>>>(),
])
export 'mocks.mocks.dart';
