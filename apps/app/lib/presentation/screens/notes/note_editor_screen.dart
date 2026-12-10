import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/note/tn_note_service.dart';
import 'package:team_notes/data/services/team/tn_team_service.dart';
import 'package:team_notes/domain/note/note.dart';
import 'package:team_notes/domain/team/team.dart';
import 'package:team_notes/localization/localization_context.dart';
import 'package:team_notes/presentation/helpers/team_access.dart';
import 'package:team_notes/presentation/routing/routing_names.dart';
import 'package:team_notes/presentation/routing/unsaved_changes_guard.dart';
import 'package:team_notes/presentation/screens/notes/note_editor_controller.dart';
import 'package:team_notes/presentation/styling/spacing_styles.dart';
import 'package:team_notes/presentation/styling/tn_theme.dart';
import 'package:team_notes/presentation/widgets/form/tn_button.dart';
import 'package:team_notes/presentation/widgets/form/tn_dialog.dart';
import 'package:team_notes/presentation/widgets/form/tn_text_field.dart';
import 'package:team_notes/presentation/widgets/page/tn_state.dart';
import 'package:team_notes/presentation/widgets/scaffolds/tn_scaffold.dart';
import 'package:team_notes/presentation/widgets/tn_snack_bar.dart';

/// Creates a note when [noteId] is null, otherwise shows it: editable for an owner or editor, read-only for a viewer.
class NoteEditorScreen extends HookConsumerWidget {
  const NoteEditorScreen({super.key, required this.teamId, this.noteId});

  final String teamId;
  final String? noteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(teamProvider(teamId: teamId));
    final userId = ref.watch(authIdChangesProvider).value;
    final editor = ref.watch(noteEditorControllerProvider);
    final lastNote = useRef<Note?>(null);
    final lastAction = useRef<NoteEditorOutcome?>(null);
    final noteId = this.noteId;
    // A new note needs only the team; an existing one also needs the note list it lives in.
    final notes = noteId == null ? null : ref.watch(teamNotesProvider(teamId: teamId));
    final title = noteId == null ? context.loc.noteEditorNewTitle : context.loc.noteEditorReadTitle;

    TnScaffold notAvailable({required String message}) => TnScaffold(
      title: title,
      body: TnState.empty(
        title: message,
        icon: Icons.search_off_outlined,
        actionLabel: context.loc.backToTeams,
        onAction: () => context.goNamed(RoutingNames.teams.name),
      ),
    );

    if (isTeamGone(team: team, userId: userId)) return notAvailable(message: context.loc.teamGoneTitle);
    if (team.hasError || (notes?.hasError ?? false)) {
      return TnScaffold(
        title: title,
        body: TnState.error(
          body: context.loc.notesLoadError,
          onRetry: () {
            ref.invalidate(teamProvider(teamId: teamId));
            ref.invalidate(teamNotesProvider(teamId: teamId));
          },
        ),
      );
    }

    final currentTeam = team.value;
    if (currentTeam == null || userId == null || (notes != null && !notes.hasValue)) {
      return TnScaffold(title: title, body: const TnState.loading());
    }

    if (noteId == null && !currentTeam.canWriteNotes(userId: userId)) {
      return TnScaffold(
        title: title,
        body: TnState.empty(
          title: context.loc.noteCreateNotAllowedTitle,
          body: context.loc.noteCreateNotAllowedBody,
          icon: Icons.lock_outline,
          actionLabel: context.loc.backToTeam,
          onAction: () => context.goNamed(RoutingNames.teamDetail.name, pathParameters: {RoutingNames.teamIdParam: teamId}),
        ),
      );
    }

    final found = noteId == null ? null : notes?.value?.where((note) => note.id == noteId).firstOrNull;
    if (found != null) lastNote.value = found;
    if (found != null && editor.hasError) lastAction.value = null;
    // Our own delete drops the note from the live list before the write returns, and a refused one restores it only later.
    final ownDelete = lastAction.value == NoteEditorOutcome.deleted && (editor.hasError || editor.value == NoteEditorOutcome.deleted);
    final note = found ?? (editor.isLoading || ownDelete ? lastNote.value : null);
    if (noteId != null && note == null) return notAvailable(message: context.loc.noteNotFound);

    return NoteEditorForm(
      key: ValueKey(note?.id),
      team: currentTeam,
      userId: userId,
      note: note,
      onActionStarted: ({required action}) => lastAction.value = action,
    );
  }
}

class NoteEditorForm extends HookConsumerWidget {
  const NoteEditorForm({super.key, required this.team, required this.userId, required this.note, required this.onActionStarted});

  final Team team;
  final String userId;
  final Note? note;
  final void Function({required NoteEditorOutcome action}) onActionStarted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formKey = useMemoized(GlobalKey<FormState>.new);
    final titleController = useTextEditingController(text: note?.title ?? '');
    final bodyController = useTextEditingController(text: note?.body ?? '');
    final state = ref.watch(noteEditorControllerProvider);
    final canWrite = team.canWriteNotes(userId: userId);
    final existing = note;
    final canDelete = existing != null && team.canDeleteNote(userId: userId, note: existing);
    useListenable(useMemoized(() => Listenable.merge([titleController, bodyController]), [titleController, bodyController]));
    final isDirty = canWrite && (titleController.text != (note?.title ?? '') || bodyController.text != (note?.body ?? ''));
    final dirty = useRef(false)..value = isDirty;
    final mayLeaveFreely = useRef(false);
    final guard = ref.watch(unsavedChangesGuardProvider);

    ref.listen(noteEditorControllerProvider, (_, next) {
      if (next case AsyncError(:final error)) TnSnackBar.showError(context: context, exception: error);
    });

    Future<bool> confirmDiscard() async {
      final discard = await showTnDialog<bool>(
        context: context,
        builder: (dialogContext) => TnDialog(
          title: dialogContext.loc.discardChangesTitle,
          content: Text(dialogContext.loc.discardChangesBody),
          actions: [
            TnButton(text: dialogContext.loc.discardChangesKeepEditing, type: TnButtonType.text, onPressed: () => Navigator.of(dialogContext).pop(false)),
            TnButton(text: dialogContext.loc.discardChangesConfirm, type: TnButtonType.destructive, onPressed: () => Navigator.of(dialogContext).pop(true)),
          ],
        ),
      );
      if (discard == true) mayLeaveFreely.value = true;
      return discard ?? false;
    }

    useEffect(() {
      Future<bool> mayLeave() async {
        if (!dirty.value || mayLeaveFreely.value || !context.mounted) return true;
        return confirmDiscard();
      }

      guard.register(mayLeave: mayLeave);
      return () => guard.unregister(mayLeave: mayLeave);
    }, [guard]);

    Future<void> save() async {
      if (state.isLoading || !(formKey.currentState?.validate() ?? false)) return;
      final messenger = ScaffoldMessenger.of(context);
      final colors = context.color;
      final message = context.loc.noteSaved;
      onActionStarted(action: NoteEditorOutcome.saved);
      final saved = await ref
          .read(noteEditorControllerProvider.notifier)
          .save(team: team, noteId: existing?.id, title: titleController.text, body: bodyController.text);
      if (!saved) return;
      mayLeaveFreely.value = true;
      TnSnackBar.showSuccessOn(messenger: messenger, colors: colors, message: message);
      // The person may have opened another page meanwhile; only this editor leaves for the team.
      if (!context.mounted || !(ModalRoute.isCurrentOf(context) ?? true)) return;
      context.goNamed(RoutingNames.teamDetail.name, pathParameters: {RoutingNames.teamIdParam: team.id});
    }

    Future<void> delete() async {
      if (existing == null) return;
      final confirmed = await showTnDialog<bool>(
        context: context,
        builder: (dialogContext) => TnDialog(
          title: dialogContext.loc.deleteNoteTitle,
          content: Text(dialogContext.loc.deleteNoteBody),
          actions: [
            TnButton(text: dialogContext.loc.cancel, type: TnButtonType.text, onPressed: () => Navigator.of(dialogContext).pop(false)),
            TnButton(text: dialogContext.loc.delete, type: TnButtonType.destructive, onPressed: () => Navigator.of(dialogContext).pop(true)),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
      final router = GoRouter.of(context);
      final messenger = ScaffoldMessenger.of(context);
      final colors = context.color;
      final message = context.loc.noteDeleted;
      onActionStarted(action: NoteEditorOutcome.deleted);
      final deleted = await ref.read(noteEditorControllerProvider.notifier).delete(team: team, note: existing);
      if (!deleted) return;
      mayLeaveFreely.value = true;
      TnSnackBar.showSuccessOn(messenger: messenger, colors: colors, message: message);
      router.goNamed(RoutingNames.teamDetail.name, pathParameters: {RoutingNames.teamIdParam: team.id});
    }

    final title = !canWrite
        ? context.loc.noteEditorReadTitle
        : existing == null
        ? context.loc.noteEditorNewTitle
        : context.loc.noteEditorEditTitle;

    return PopScope(
      canPop: !isDirty || mayLeaveFreely.value,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !await confirmDiscard() || !context.mounted) return;
        context.pop();
      },
      child: TnScaffold(
        title: title,
        actions: [
          if (canDelete) IconButton(tooltip: context.loc.deleteNoteTooltip, icon: const Icon(Icons.delete_outline), onPressed: state.isLoading ? null : delete),
        ],
        body: Form(
          key: formKey,
          child: ListView(
            padding: const EdgeInsets.all(SpacingStyles.mediumSpacing),
            children: [
              TnTextField(
                label: context.loc.noteTitleLabel,
                controller: titleController,
                readOnly: !canWrite,
                autofocus: canWrite && existing == null,
                maxLength: NoteLimits.titleMaxLength,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: SpacingStyles.mediumSpacing),
              TnTextField(
                label: context.loc.noteBodyLabel,
                controller: bodyController,
                readOnly: !canWrite,
                isRequired: false,
                maxLength: NoteLimits.bodyMaxLength,
                minLines: 6,
                maxLines: null,
                keyboardType: TextInputType.multiline,
              ),
              if (canWrite) ...[
                const SizedBox(height: SpacingStyles.largeSpacing),
                TnButton(text: context.loc.save, isLoading: state.isLoading, onPressed: save),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
