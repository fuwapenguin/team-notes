import 'package:team_notes/domain/account/account_deletion_result.dart';
import 'package:team_notes/domain/account/account_export.dart';

abstract class AccountFunctionsRepository {
  Future<AccountExport> exportMyData();

  Future<AccountDeletionResult> deleteMyAccount();
}
