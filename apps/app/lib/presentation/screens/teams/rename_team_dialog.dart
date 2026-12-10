import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/domain/team/team.dart';
import 'package:team_notes/localization/localization_context.dart';
import 'package:team_notes/presentation/hooks/use_error_until_edited.dart';
import 'package:team_notes/presentation/screens/teams/rename_team_controller.dart';
import 'package:team_notes/presentation/widgets/form/tn_button.dart';
import 'package:team_notes/presentation/widgets/form/tn_dialog.dart';
import 'package:team_notes/presentation/widgets/form/tn_inline_error.dart';
import 'package:team_notes/presentation/widgets/form/tn_text_field.dart';

/// Pops with true when the team was renamed; a refusal stays in the dialog.
class RenameTeamDialog extends HookConsumerWidget {
  const RenameTeamDialog({super.key, required this.team});

  final Team team;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formKey = useMemoized(GlobalKey<FormState>.new);
    final nameController = useTextEditingController(text: team.name);
    final state = ref.watch(renameTeamControllerProvider);
    final name = useValueListenable(nameController).text;
    final error = useErrorUntilEdited(state: state, input: name);

    Future<void> submit() async {
      if (state.isLoading || !(formKey.currentState?.validate() ?? false)) return;
      final renamed = await ref.read(renameTeamControllerProvider.notifier).renameTeam(team: team, name: nameController.text);
      if (renamed && context.mounted) Navigator.of(context).pop(true);
    }

    return TnDialog(
      title: context.loc.renameTeamTitle,
      content: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            TnTextField(
              label: context.loc.teamNameLabel,
              controller: nameController,
              autofocus: true,
              maxLength: TeamLimits.nameMaxLength,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => submit(),
            ),
            if (error != null) TnInlineError(error: error),
          ],
        ),
      ),
      actions: [
        TnButton(text: context.loc.cancel, type: TnButtonType.text, isEnabled: !state.isLoading, onPressed: () => Navigator.of(context).pop(false)),
        TnButton(text: context.loc.save, isLoading: state.isLoading, onPressed: submit),
      ],
    );
  }
}
