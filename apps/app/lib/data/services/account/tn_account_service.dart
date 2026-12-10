import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/repositories/firebase_functions/firebase_functions_account_repository.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/domain/account/account_deletion_result.dart';
import 'package:team_notes/domain/account/account_export.dart';
import 'package:team_notes/domain/repository_interfaces/account_functions_repository.dart';
import 'package:team_notes/domain/repository_interfaces/auth_repository.dart';

part 'tn_account_service.g.dart';

@Riverpod(keepAlive: true)
TnAccountService tnAccountService(Ref ref) {
  return TnAccountService(accountRepository: ref.watch(accountFunctionsRepositoryProvider), authRepository: ref.watch(authRepositoryProvider));
}

class TnAccountService {
  TnAccountService({required this._accountRepository, required this._authRepository});

  final AccountFunctionsRepository _accountRepository;
  final AuthRepository _authRepository;

  Future<AccountExport> exportMyData() => _accountRepository.exportMyData();

  /// The backend removes the sign-in last; signing out here clears the local session it leaves behind.
  Future<AccountDeletionResult> deleteMyAccount() async {
    final result = await _accountRepository.deleteMyAccount();
    await _authRepository.signOut();
    return result;
  }
}
