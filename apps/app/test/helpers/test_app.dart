import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/localization/app_localizations.dart';
import 'package:team_notes/localization/tn_localizations_delegates.dart';
import 'package:team_notes/presentation/routing/routing_names.dart';
import 'package:team_notes/presentation/styling/tn_theme.dart';

const Locale en = Locale('en');
const Locale nl = Locale('nl');

/// What a stub destination shows, so a test can assert where navigation went.
String routeMarker({required TnRoute route}) => 'route:${route.name}';

GoRoute _stub({required TnRoute route, required String path, List<RouteBase> routes = const []}) {
  return GoRoute(
    path: path,
    name: route.name,
    builder: (context, state) => Scaffold(body: Text(routeMarker(route: route))),
    routes: routes,
  );
}

/// Pumps [child] inside the app's theme, localizations and a router that knows every route name; it returns the
/// localizations for asserting on text.
Future<AppLocalizations> pumpTestApp({
  required WidgetTester tester,
  required Widget child,
  List<Override> overrides = const [],
  Locale locale = en,
}) async {
  final router = GoRouter(
    initialLocation: '/under-test',
    routes: [
      GoRoute(path: '/under-test', builder: (context, state) => child),
      _stub(route: RoutingNames.splash, path: RoutingNames.splash.location),
      _stub(route: RoutingNames.signIn, path: RoutingNames.signIn.location),
      _stub(route: RoutingNames.signUp, path: RoutingNames.signUp.location),
      _stub(route: RoutingNames.verifyEmail, path: RoutingNames.verifyEmail.location),
      _stub(route: RoutingNames.account, path: RoutingNames.account.location),
      _stub(
        route: RoutingNames.teams,
        path: RoutingNames.teams.location,
        routes: [
          _stub(
            route: RoutingNames.teamDetail,
            path: RoutingNames.teamDetail.path,
            routes: [
              _stub(route: RoutingNames.noteCreate, path: RoutingNames.noteCreate.path),
              _stub(route: RoutingNames.noteEdit, path: RoutingNames.noteEdit.path),
              _stub(route: RoutingNames.members, path: RoutingNames.members.path),
            ],
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp.router(
        theme: TnTheme.light,
        locale: locale,
        localizationsDelegates: tnLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await tester.pump();
  return lookupAppLocalizations(locale);
}

/// The error a controller leaves in its state, as the screen's listener sees it.
Matcher isAsyncErrorOf<T>() => isA<AsyncError<Object?>>().having((state) => state.error, 'error', isA<T>());
