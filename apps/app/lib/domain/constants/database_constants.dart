class DatabaseConstants {
  static const String usersCollection = 'users';
  static const String teamsCollection = 'teams';
  static const String notesSubcollection = 'notes';
  // Read by the team owner only; written by the backend, never by the app.
  static const String auditLogSubcollection = 'auditLog';
}
