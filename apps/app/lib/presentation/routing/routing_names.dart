class RoutingNames {
  static const splash = TnRoute(name: 'splash', path: 'splash');
  static const signIn = TnRoute(name: 'signIn', path: 'sign-in');
  static const signUp = TnRoute(name: 'signUp', path: 'sign-up');
  static const verifyEmail = TnRoute(name: 'verifyEmail', path: 'verify-email');
  static const teams = TnRoute(name: 'teams', path: 'teams');

  static const teamIdParam = 'teamId';
  static const noteIdParam = 'noteId';

  /// Where a deep link was headed while the sign-in state was still loading.
  static const fromQueryParam = 'from';

  static const teamDetail = TnRoute(name: 'teamDetail', path: ':$teamIdParam');
  static const noteCreate = TnRoute(name: 'noteCreate', path: 'notes/new');
  static const noteEdit = TnRoute(name: 'noteEdit', path: 'notes/:$noteIdParam');
  static const members = TnRoute(name: 'members', path: 'members');
  static const account = TnRoute(name: 'account', path: 'account');
}

class TnRoute {
  const TnRoute({required this.name, required this.path});

  final String name;
  final String path;

  /// The location of a top-level route.
  String get location => '/$path';
}
