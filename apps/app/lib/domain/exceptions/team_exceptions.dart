class TeamNotFoundException implements Exception {}

class TeamNameInvalidException implements Exception {}

class TeamDataInvalidException implements Exception {}

// The rules delete a team only while its owner is the sole member.
class TeamHasOtherMembersException implements Exception {}

class PermissionDeniedException implements Exception {}
