class AccountDeletionResult {
  const AccountDeletionResult({required this.deletedTeams, required this.leftTeams, required this.anonymisedNotes});

  final int deletedTeams;
  final int leftTeams;
  final int anonymisedNotes;
}
