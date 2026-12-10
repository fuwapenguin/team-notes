import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/presentation/routing/routing_names.dart';

/// Pure, so every branch is testable; [holdSignUp] keeps sign-up open while its profile is written, and an unverified email keeps a
/// signed-in account on the verify screen, with the account screen still open so export and deletion never wait on a verification.
String? authRedirect({required AsyncValue<String?> authId, required Uri uri, required bool emailVerified, bool holdSignUp = false}) {
  final location = uri.path;
  final isSplash = location == RoutingNames.splash.location;
  final isSignUp = location == RoutingNames.signUp.location;
  final isAuthPage = location == RoutingNames.signIn.location || isSignUp;
  final isVerifyEmail = location == RoutingNames.verifyEmail.location;
  final isAccount = location == RoutingNames.account.location;

  if (authId.isLoading && !authId.hasValue && !authId.hasError) {
    if (isSplash) return null;
    return _withFrom(path: RoutingNames.splash.location, from: uri.toString());
  }

  final signedIn = !authId.hasError && authId.value != null;
  if (!signedIn) {
    if (isAuthPage) return null;
    // Only a cold-start deep link (parked on the splash) survives; after a sign-out the page belonged to the previous user.
    final from = isSplash ? _safeFrom(uri: uri) : null;
    return from == null ? RoutingNames.signIn.location : _withFrom(path: RoutingNames.signIn.location, from: from);
  }

  if (isSignUp && holdSignUp) return null;
  if (!emailVerified) {
    if (isVerifyEmail || isAccount) return null;
    final from = isSplash || isAuthPage ? _safeFrom(uri: uri) : null;
    return from == null ? RoutingNames.verifyEmail.location : _withFrom(path: RoutingNames.verifyEmail.location, from: from);
  }
  if (isSplash || isAuthPage || isVerifyEmail) return _safeFrom(uri: uri) ?? RoutingNames.teams.location;
  return null;
}

String _withFrom({required String path, required String from}) => Uri(path: path, queryParameters: {RoutingNames.fromQueryParam: from}).toString();

String? _safeFrom({required Uri uri}) {
  final from = uri.queryParameters[RoutingNames.fromQueryParam];
  return from != null && _isResumable(from) ? from : null;
}

// Only an in-app path: a `from` of `//host` or `https://…` would make the app leave for another site.
bool _isResumable(String location) {
  if (!location.startsWith('/') || location.startsWith('//')) return false;
  final path = Uri.tryParse(location)?.path;
  return path != null &&
      path != '/' &&
      path != RoutingNames.splash.location &&
      path != RoutingNames.signIn.location &&
      path != RoutingNames.signUp.location &&
      path != RoutingNames.verifyEmail.location;
}
