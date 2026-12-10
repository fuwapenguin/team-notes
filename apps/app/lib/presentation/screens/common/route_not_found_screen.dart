import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/localization/localization_context.dart';
import 'package:team_notes/presentation/routing/routing_names.dart';
import 'package:team_notes/presentation/widgets/page/tn_state.dart';
import 'package:team_notes/presentation/widgets/scaffolds/tn_scaffold.dart';

class RouteNotFoundScreen extends StatelessWidget {
  const RouteNotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return TnScaffold(
      title: context.loc.appTitle,
      body: TnState.empty(
        title: context.loc.routeNotFoundTitle,
        body: context.loc.routeNotFoundBody,
        icon: Icons.explore_off_outlined,
        actionLabel: context.loc.backToTeams,
        onAction: () => context.goNamed(RoutingNames.teams.name),
      ),
    );
  }
}
