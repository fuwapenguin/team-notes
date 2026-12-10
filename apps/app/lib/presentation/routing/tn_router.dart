import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/presentation/routing/auth_redirect.dart';
import 'package:team_notes/presentation/routing/email_verification_status.dart';
import 'package:team_notes/presentation/routing/router_refresh_notifier.dart';
import 'package:team_notes/presentation/routing/routing_names.dart';
import 'package:team_notes/presentation/routing/sign_up_in_progress.dart';
import 'package:team_notes/presentation/routing/unsaved_changes_guard.dart';
import 'package:team_notes/presentation/screens/account/account_screen.dart';
import 'package:team_notes/presentation/screens/authentication/sign_in_screen.dart';
import 'package:team_notes/presentation/screens/authentication/sign_up_screen.dart';
import 'package:team_notes/presentation/screens/authentication/splash_screen.dart';
import 'package:team_notes/presentation/screens/authentication/verify_email_screen.dart';
import 'package:team_notes/presentation/screens/common/route_not_found_screen.dart';
import 'package:team_notes/presentation/screens/members/members_screen.dart';
import 'package:team_notes/presentation/screens/notes/note_editor_screen.dart';
import 'package:team_notes/presentation/screens/teams/team_detail_screen.dart';
import 'package:team_notes/presentation/screens/teams/teams_screen.dart';

part 'tn_router.g.dart';

@Riverpod(keepAlive: true)
GoRouter tnRouter(Ref ref) {
  final refresher = RouterRefreshNotifier();
  ref
    ..listen(authIdChangesProvider, (_, _) => refresher.refresh())
    ..listen(signUpInProgressProvider, (_, _) => refresher.refresh())
    ..listen(emailVerificationStatusProvider, (_, _) => refresher.refresh());
  ref.onDispose(refresher.dispose);

  // Browser back on the web reaches the router, not the editor's PopScope. Signed out, nothing could be saved anyway.
  Future<bool> mayLeaveEditor(BuildContext context, GoRouterState state) async {
    if (ref.read(authIdChangesProvider).value == null) return true;
    return ref.read(unsavedChangesGuardProvider).mayLeave();
  }

  return GoRouter(
    initialLocation: RoutingNames.splash.location,
    refreshListenable: refresher,
    // Never the raw GoException: it can echo the location the person typed.
    errorBuilder: (context, state) => const RouteNotFoundScreen(),
    redirect: (context, state) => authRedirect(
      authId: ref.read(authIdChangesProvider),
      uri: state.uri,
      emailVerified: ref.read(emailVerificationStatusProvider),
      holdSignUp: ref.read(signUpInProgressProvider),
    ),
    routes: [
      GoRoute(path: RoutingNames.splash.location, name: RoutingNames.splash.name, builder: (context, state) => const SplashScreen()),
      GoRoute(path: RoutingNames.signIn.location, name: RoutingNames.signIn.name, builder: (context, state) => const SignInScreen()),
      GoRoute(path: RoutingNames.signUp.location, name: RoutingNames.signUp.name, builder: (context, state) => const SignUpScreen()),
      GoRoute(path: RoutingNames.verifyEmail.location, name: RoutingNames.verifyEmail.name, builder: (context, state) => const VerifyEmailScreen()),
      GoRoute(path: RoutingNames.account.location, name: RoutingNames.account.name, builder: (context, state) => const AccountScreen()),
      GoRoute(
        path: RoutingNames.teams.location,
        name: RoutingNames.teams.name,
        builder: (context, state) => const TeamsScreen(),
        routes: [
          GoRoute(
            path: RoutingNames.teamDetail.path,
            name: RoutingNames.teamDetail.name,
            builder: (context, state) => TeamDetailScreen(teamId: state.pathParameters[RoutingNames.teamIdParam]!),
            routes: [
              GoRoute(
                path: RoutingNames.noteCreate.path,
                name: RoutingNames.noteCreate.name,
                onExit: mayLeaveEditor,
                builder: (context, state) => NoteEditorScreen(teamId: state.pathParameters[RoutingNames.teamIdParam]!),
              ),
              GoRoute(
                path: RoutingNames.noteEdit.path,
                name: RoutingNames.noteEdit.name,
                onExit: mayLeaveEditor,
                builder: (context, state) =>
                    NoteEditorScreen(teamId: state.pathParameters[RoutingNames.teamIdParam]!, noteId: state.pathParameters[RoutingNames.noteIdParam]),
              ),
              GoRoute(
                path: RoutingNames.members.path,
                name: RoutingNames.members.name,
                builder: (context, state) => MembersScreen(teamId: state.pathParameters[RoutingNames.teamIdParam]!),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
