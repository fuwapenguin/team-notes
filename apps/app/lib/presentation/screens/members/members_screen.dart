import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/team/tn_team_service.dart';
import 'package:team_notes/domain/team/team.dart';
import 'package:team_notes/localization/localization_context.dart';
import 'package:team_notes/presentation/helpers/team_access.dart';
import 'package:team_notes/presentation/helpers/team_role_labels.dart';
import 'package:team_notes/presentation/routing/routing_names.dart';
import 'package:team_notes/presentation/screens/members/add_member_dialog.dart';
import 'package:team_notes/presentation/screens/members/remove_member_controller.dart';
import 'package:team_notes/presentation/styling/spacing_styles.dart';
import 'package:team_notes/presentation/styling/text_style_context.dart';
import 'package:team_notes/presentation/styling/tn_theme.dart';
import 'package:team_notes/presentation/widgets/form/tn_button.dart';
import 'package:team_notes/presentation/widgets/form/tn_card.dart';
import 'package:team_notes/presentation/widgets/form/tn_dialog.dart';
import 'package:team_notes/presentation/widgets/page/tn_state.dart';
import 'package:team_notes/presentation/widgets/scaffolds/tn_scaffold.dart';
import 'package:team_notes/presentation/widgets/tn_snack_bar.dart';

class MembersScreen extends HookConsumerWidget {
  const MembersScreen({super.key, required this.teamId});

  final String teamId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(teamProvider(teamId: teamId));
    final userId = ref.watch(authIdChangesProvider).value;
    final removal = ref.watch(removeMemberControllerProvider);
    final lastTeam = useRef<Team?>(null);

    ref.listen(removeMemberControllerProvider, (_, next) {
      if (next case AsyncError(:final error)) TnSnackBar.showError(context: context, exception: error);
    });

    final current = team.value;
    final gone = isTeamGone(team: team, userId: userId);
    if (!gone && current != null) lastTeam.value = current;

    if (gone) {
      // Our own leave cuts off the team stream before the call returns: the list stays until it settles and we leave.
      final leaving = lastTeam.value;
      if ((removal.isLoading || removal.value == MemberRemovalOutcome.left) && leaving != null && userId != null) {
        return _MemberList(team: leaving, userId: userId);
      }
      return TnScaffold(
        title: context.loc.membersTitle,
        body: TnState.empty(
          title: context.loc.teamGoneTitle,
          body: context.loc.teamGoneBody,
          icon: Icons.group_off_outlined,
          actionLabel: context.loc.backToTeams,
          onAction: () => context.goNamed(RoutingNames.teams.name),
        ),
      );
    }
    if (current != null && userId != null) return _MemberList(team: current, userId: userId);
    if (team.hasError) {
      return TnScaffold(
        title: context.loc.membersTitle,
        body: TnState.error(
          body: context.loc.teamLoadError,
          onRetry: () => ref.invalidate(teamProvider(teamId: teamId)),
        ),
      );
    }
    return TnScaffold(title: context.loc.membersTitle, body: const TnState.loading());
  }
}

class _MemberList extends ConsumerWidget {
  const _MemberList({required this.team, required this.userId});

  final Team team;
  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final removing = ref.watch(removeMemberControllerProvider).isLoading;
    final isOwner = team.canManageMembers(userId: userId);
    // Owner first, then by role, so the list reads the same for everyone.
    final members = [...team.memberIds]..sort((a, b) => (team.roleOf(userId: a)?.index ?? 99).compareTo(team.roleOf(userId: b)?.index ?? 99));

    Future<bool> confirm({required String title, required String body, required String action}) async {
      final confirmed = await showTnDialog<bool>(
        context: context,
        builder: (dialogContext) => TnDialog(
          title: title,
          content: Text(body),
          actions: [
            TnButton(text: context.loc.cancel, type: TnButtonType.text, onPressed: () => Navigator.of(dialogContext).pop(false)),
            TnButton(text: action, type: TnButtonType.destructive, onPressed: () => Navigator.of(dialogContext).pop(true)),
          ],
        ),
      );
      return confirmed ?? false;
    }

    Future<void> remove(String memberId) async {
      final ok = await confirm(title: context.loc.removeMemberTitle, body: context.loc.removeMemberBody, action: context.loc.removeMemberConfirm);
      if (!ok || !context.mounted) return;
      final removed = await ref.read(removeMemberControllerProvider.notifier).removeMember(team: team, memberId: memberId);
      if (removed && context.mounted) TnSnackBar.showSuccess(context: context, message: context.loc.memberRemoved);
    }

    Future<void> leave() async {
      final ok = await confirm(title: context.loc.leaveTeamTitle, body: context.loc.leaveTeamBody, action: context.loc.leaveTeamConfirm);
      if (!ok || !context.mounted) return;
      // Captured first: leaving cuts off the team stream before the call returns, and this widget may be gone by then.
      final router = GoRouter.of(context);
      final messenger = ScaffoldMessenger.of(context);
      final colors = context.color;
      final message = context.loc.teamLeft;
      final left = await ref.read(removeMemberControllerProvider.notifier).removeMember(team: team, memberId: userId);
      if (!left) return;
      TnSnackBar.showSuccessOn(messenger: messenger, colors: colors, message: message);
      router.goNamed(RoutingNames.teams.name);
    }

    Future<void> addMember() async {
      final added = await showTnDialog<bool>(
        context: context,
        builder: (_) => AddMemberDialog(team: team),
      );
      if (added == true && context.mounted) TnSnackBar.showSuccess(context: context, message: context.loc.memberAdded);
    }

    return TnScaffold(
      title: context.loc.membersTitle,
      floatingActionButton: isOwner
          ? FloatingActionButton.extended(onPressed: addMember, icon: const Icon(Icons.person_add_alt), label: Text(context.loc.addMemberButton))
          : null,
      body: ListView(
        padding: const EdgeInsets.all(SpacingStyles.mediumSpacing),
        children: [
          Text(context.loc.membersPrivacyNote, style: context.textStyle.bodySmall?.copyWith(color: context.color.onSurfaceMuted)),
          const SizedBox(height: SpacingStyles.mediumSpacing),
          for (final memberId in members) ...[
            _MemberRow(
              memberId: memberId,
              role: team.roleOf(userId: memberId),
              isYou: memberId == userId,
              onRemove: isOwner && team.canRemoveMember(userId: userId, memberId: memberId) && memberId != userId && !removing ? () => remove(memberId) : null,
            ),
            const SizedBox(height: SpacingStyles.compactSpacing),
          ],
          if (!isOwner) ...[
            const SizedBox(height: SpacingStyles.largeSpacing),
            TnButton(text: context.loc.leaveTeamButton, type: TnButtonType.destructive, isLoading: removing, onPressed: leave),
          ],
        ],
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.memberId, required this.role, required this.isYou, required this.onRemove});

  final String memberId;
  final TeamRole? role;
  final bool isYou;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final memberRole = role;
    return TnCard(
      child: Row(
        children: [
          Icon(isYou ? Icons.person : Icons.person_outline, color: context.color.onSurfaceMuted),
          const SizedBox(width: SpacingStyles.compactSpacing),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(isYou ? context.loc.memberYou : memberId, style: context.textStyle.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (memberRole != null)
                  Text(
                    teamRoleLabel(loc: context.loc, role: memberRole),
                    style: context.textStyle.bodyMedium?.copyWith(color: context.color.onSurfaceMuted),
                  ),
              ],
            ),
          ),
          if (onRemove != null) IconButton(tooltip: context.loc.removeMemberTooltip, icon: const Icon(Icons.person_remove_outlined), onPressed: onRemove),
        ],
      ),
    );
  }
}
