import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/team/tn_team_service.dart';
import 'package:team_notes/domain/team/team.dart';
import 'package:team_notes/localization/localization_context.dart';
import 'package:team_notes/presentation/helpers/team_role_labels.dart';
import 'package:team_notes/presentation/routing/routing_names.dart';
import 'package:team_notes/presentation/screens/teams/create_team_dialog.dart';
import 'package:team_notes/presentation/styling/spacing_styles.dart';
import 'package:team_notes/presentation/styling/text_style_context.dart';
import 'package:team_notes/presentation/styling/tn_theme.dart';
import 'package:team_notes/presentation/widgets/form/tn_card.dart';
import 'package:team_notes/presentation/widgets/form/tn_dialog.dart';
import 'package:team_notes/presentation/widgets/loading/tn_skeleton.dart';
import 'package:team_notes/presentation/widgets/page/tn_state.dart';
import 'package:team_notes/presentation/widgets/scaffolds/tn_scaffold.dart';
import 'package:team_notes/presentation/widgets/tn_snack_bar.dart';

class TeamsScreen extends ConsumerWidget {
  const TeamsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teams = ref.watch(userTeamsProvider);
    final userId = ref.watch(authIdChangesProvider).value;

    Future<void> createTeam() async {
      final teamId = await showTnDialog<String>(context: context, builder: (_) => const CreateTeamDialog());
      if (teamId == null || !context.mounted) return;
      TnSnackBar.showSuccess(context: context, message: context.loc.teamCreated);
      context.goNamed(RoutingNames.teamDetail.name, pathParameters: {RoutingNames.teamIdParam: teamId});
    }

    return TnScaffold(
      title: context.loc.teamsTitle,
      actions: [
        IconButton(
          tooltip: context.loc.accountTooltip,
          icon: const Icon(Icons.account_circle_outlined),
          onPressed: () => context.goNamed(RoutingNames.account.name),
        ),
      ],
      floatingActionButton: FloatingActionButton.extended(onPressed: createTeam, icon: const Icon(Icons.add), label: Text(context.loc.createTeamButton)),
      body: switch (teams) {
        AsyncValue(hasValue: true, value: final value?) when value.isEmpty => TnState.empty(
          title: context.loc.teamsEmptyTitle,
          body: context.loc.teamsEmptyBody,
          icon: Icons.groups_outlined,
          actionLabel: context.loc.createTeamButton,
          onAction: createTeam,
        ),
        AsyncValue(hasValue: true, value: final value?) => ListView.separated(
          padding: const EdgeInsets.all(SpacingStyles.mediumSpacing),
          itemCount: value.length,
          separatorBuilder: (_, _) => const SizedBox(height: SpacingStyles.compactSpacing),
          itemBuilder: (context, index) => _TeamRow(team: value[index], userId: userId),
        ),
        AsyncValue(hasError: true) => TnState.error(body: context.loc.teamsLoadError, onRetry: () => ref.invalidate(userTeamsProvider)),
        _ => const TnState.loading(placeholder: TnSkeletonList()),
      },
    );
  }
}

class _TeamRow extends StatelessWidget {
  const _TeamRow({required this.team, required this.userId});

  final Team team;
  final String? userId;

  @override
  Widget build(BuildContext context) {
    final role = userId == null ? null : team.roleOf(userId: userId!);
    final details = [
      if (role != null) teamRoleLabel(loc: context.loc, role: role),
      context.loc.teamMemberCount(team.memberIds.length),
    ].join(' · ');

    return TnCard(
      onTap: () => context.goNamed(RoutingNames.teamDetail.name, pathParameters: {RoutingNames.teamIdParam: team.id}),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(team.name, style: context.textStyle.titleMedium),
                const SizedBox(height: SpacingStyles.extraSmallSpacing),
                Text(details, style: context.textStyle.bodyMedium?.copyWith(color: context.color.onSurfaceMuted)),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: context.color.onSurfaceMuted),
        ],
      ),
    );
  }
}
