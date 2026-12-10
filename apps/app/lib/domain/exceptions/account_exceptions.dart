// deleteMyAccount refuses while the caller owns a team that still has other members.
class OwnsTeamWithMembersException implements Exception {
  OwnsTeamWithMembersException({required this.teamIds});

  final List<String> teamIds;
}

// Every data step ran but the sign-in could not be removed yet; calling deleteMyAccount again finishes it.
class AccountDeletionIncompleteException implements Exception {}
