import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/note/tn_note_service.dart';
import 'package:team_notes/data/services/team/tn_team_service.dart';
import 'package:team_notes/domain/note/note.dart';
import 'package:team_notes/domain/team/team.dart';
import 'package:team_notes/localization/localization_context.dart';
import 'package:team_notes/presentation/helpers/team_access.dart';
import 'package:team_notes/presentation/routing/routing_names.dart';
import 'package:team_notes/presentation/screens/teams/delete_team_controller.dart';
import 'package:team_notes/presentation/screens/teams/rename_team_dialog.dart';
import 'package:team_notes/presentation/styling/spacing_styles.dart';
import 'package:team_notes/presentation/styling/text_style_context.dart';
import 'package:team_notes/presentation/styling/tn_theme.dart';
import 'package:team_notes/presentation/widgets/form/tn_button.dart';
import 'package:team_notes/presentation/widgets/form/tn_card.dart';
import 'package:team_notes/presentation/widgets/form/tn_dialog.dart';
import 'package:team_notes/presentation/widgets/loading/tn_skeleton.dart';
import 'package:team_notes/presentation/widgets/page/tn_state.dart';
import 'package:team_notes/presentation/widgets/scaffolds/tn_scaffold.dart';
import 'package:team_notes/presentation/widgets/tn_snack_bar.dart';

class TeamDetailScreen extends HookConsumerWidget {
  const TeamDetailScreen({super.key, required this.teamId});

  final String teamId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(teamProvider(teamId: teamId));
    final userId = ref.watch(authIdChangesProvider).value;
    final deleting = ref.watch(deleteTeamControllerProvider);
    final lastTeam = useRef<Team?>(null);
    final awaitingRestore = useRef(false);

    ref.listen(deleteTeamControllerProvider, (_, next) {
      if (next case AsyncError(:final error)) {
        awaitingRestore.value = isTeamGone(
          team: ref.read(teamProvider(teamId: teamId)),
          userId: ref.read(authIdChangesProvider).value,
        );
        TnSnackBar.showError(context: context, exception: error);
      }
    });

    final current = team.value;
    final gone = isTeamGone(team: team, userId: userId);
    if (!gone && current != null) {
      lastTeam.value = current;
      awaitingRestore.value = false;
    }

    if (gone) {
      // Our own delete empties the team stream before the write returns: a loader until we leave, not "team not available".
      if (deleting.isLoading || deleting.value == true) return TnScaffold(title: context.loc.appTitle, body: const TnState.loading());
      // A refused delete restores the team only after the refusal arrives.
      final restoring = lastTeam.value;
      if (awaitingRestore.value && restoring != null && userId != null) return _TeamNotes(team: restoring, userId: userId);
      return TnScaffold(
        title: context.loc.appTitle,
        body: TnState.empty(
          title: context.loc.teamGoneTitle,
          body: context.loc.teamGoneBody,
          icon: Icons.group_off_outlined,
          actionLabel: context.loc.backToTeams,
          onAction: () => context.goNamed(RoutingNames.teams.name),
        ),
      );
    }
    if (current != null && userId != null) return _TeamNotes(team: current, userId: userId);
    if (team.hasError) {
      return TnScaffold(
        title: context.loc.appTitle,
        body: TnState.error(
          body: context.loc.teamLoadError,
          onRetry: () => ref.invalidate(teamProvider(teamId: teamId)),
        ),
      );
    }
    return TnScaffold(
      title: context.loc.appTitle,
      body: const TnState.loading(placeholder: TnSkeletonList()),
    );
  }
}

class _TeamNotes extends ConsumerWidget {
  const _TeamNotes({required this.team, required this.userId});

  final Team team;
  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(teamNotesProvider(teamId: team.id));
    final deleting = ref.watch(deleteTeamControllerProvider).isLoading;
    final canWrite = team.canWriteNotes(userId: userId);
    final isOwner = team.isOwner(userId: userId);
    final teamParams = {RoutingNames.teamIdParam: team.id};

    Future<void> rename() async {
      final renamed = await showTnDialog<bool>(
        context: context,
        builder: (_) => RenameTeamDialog(team: team),
      );
      if (renamed == true && context.mounted) TnSnackBar.showSuccess(context: context, message: context.loc.teamRenamed);
    }

    Future<void> explainDeleteBlocked() async {
      final openMembers = await showTnDialog<bool>(
        context: context,
        builder: (dialogContext) => TnDialog(
          title: dialogContext.loc.deleteTeamBlockedTitle,
          content: Text(dialogContext.loc.deleteTeamBlockedBody),
          actions: [
            TnButton(text: dialogContext.loc.close, type: TnButtonType.text, onPressed: () => Navigator.of(dialogContext).pop(false)),
            TnButton(text: dialogContext.loc.deleteTeamBlockedMembersButton, onPressed: () => Navigator.of(dialogContext).pop(true)),
          ],
        ),
      );
      if (openMembers == true && context.mounted) context.goNamed(RoutingNames.members.name, pathParameters: teamParams);
    }

    Future<void> delete() async {
      if (!team.canDeleteTeam(userId: userId)) return explainDeleteBlocked();
      final confirmed = await showTnDialog<bool>(
        context: context,
        builder: (dialogContext) => TnDialog(
          title: dialogContext.loc.deleteTeamTitle,
          content: Text(dialogContext.loc.deleteTeamBody),
          actions: [
            TnButton(text: dialogContext.loc.cancel, type: TnButtonType.text, onPressed: () => Navigator.of(dialogContext).pop(false)),
            TnButton(text: dialogContext.loc.deleteTeamConfirm, type: TnButtonType.destructive, onPressed: () => Navigator.of(dialogContext).pop(true)),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
      // Captured first: the deleted team leaves the stream before the write returns, and this widget may be gone by then.
      final router = GoRouter.of(context);
      final messenger = ScaffoldMessenger.of(context);
      final colors = context.color;
      final message = context.loc.teamDeleted;
      final deleted = await ref.read(deleteTeamControllerProvider.notifier).deleteTeam(team: team);
      if (!deleted) return;
      TnSnackBar.showSuccessOn(messenger: messenger, colors: colors, message: message);
      router.goNamed(RoutingNames.teams.name);
    }

    return TnScaffold(
      title: team.name,
      actions: [
        IconButton(
          tooltip: context.loc.membersTooltip,
          icon: const Icon(Icons.group_outlined),
          onPressed: () => context.goNamed(RoutingNames.members.name, pathParameters: teamParams),
        ),
        if (isOwner) ...[
          IconButton(tooltip: context.loc.renameTeamTooltip, icon: const Icon(Icons.edit_outlined), onPressed: deleting ? null : rename),
          IconButton(tooltip: context.loc.deleteTeamTooltip, icon: const Icon(Icons.delete_outline), onPressed: deleting ? null : delete),
        ],
      ],
      floatingActionButton: canWrite
          ? FloatingActionButton.extended(
              onPressed: () => context.goNamed(RoutingNames.noteCreate.name, pathParameters: teamParams),
              icon: const Icon(Icons.note_add_outlined),
              label: Text(context.loc.newNoteButton),
            )
          : null,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!canWrite)
            Padding(
              padding: const EdgeInsets.fromLTRB(SpacingStyles.mediumSpacing, SpacingStyles.mediumSpacing, SpacingStyles.mediumSpacing, 0),
              child: TnCard(
                child: Row(
                  children: [
                    Icon(Icons.visibility_outlined, color: context.color.onSurfaceMuted),
                    const SizedBox(width: SpacingStyles.compactSpacing),
                    Expanded(child: Text(context.loc.viewerReadOnlyNotice, style: context.textStyle.bodyMedium)),
                  ],
                ),
              ),
            ),
          Expanded(
            child: switch (notes) {
              AsyncValue(hasValue: true, value: final value?) when value.isEmpty => TnState.empty(
                title: context.loc.notesEmptyTitle,
                body: canWrite ? context.loc.notesEmptyBodyWriter : context.loc.notesEmptyBodyViewer,
                icon: Icons.sticky_note_2_outlined,
              ),
              AsyncValue(hasValue: true, value: final value?) => ListView.separated(
                padding: const EdgeInsets.all(SpacingStyles.mediumSpacing),
                itemCount: value.length,
                separatorBuilder: (_, _) => const SizedBox(height: SpacingStyles.compactSpacing),
                itemBuilder: (context, index) => _NoteRow(note: value[index]),
              ),
              AsyncValue(hasError: true) => TnState.error(
                body: context.loc.notesLoadError,
                onRetry: () => ref.invalidate(teamNotesProvider(teamId: team.id)),
              ),
              _ => const TnState.loading(placeholder: TnSkeletonList()),
            },
          ),
        ],
      ),
    );
  }
}

class _NoteRow extends StatelessWidget {
  const _NoteRow({required this.note});

  final Note note;

  @override
  Widget build(BuildContext context) {
    final updatedAt = note.updatedAt;
    final locale = Localizations.localeOf(context).toLanguageTag();
    return TnCard(
      onTap: () => context.goNamed(RoutingNames.noteEdit.name, pathParameters: {RoutingNames.teamIdParam: note.teamId, RoutingNames.noteIdParam: note.id}),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(note.title, style: context.textStyle.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
          if (note.body.isNotEmpty) ...[
            const SizedBox(height: SpacingStyles.extraSmallSpacing),
            Text(note.body, style: context.textStyle.bodyMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
          ],
          if (updatedAt != null) ...[
            const SizedBox(height: SpacingStyles.smallSpacing),
            Text(
              context.loc.noteUpdatedAt(DateFormat.yMMMd(locale).add_Hm().format(updatedAt)),
              style: context.textStyle.bodySmall?.copyWith(color: context.color.onSurfaceMuted),
            ),
          ],
        ],
      ),
    );
  }
}
