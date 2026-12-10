import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/domain/team/team.dart';
import 'package:team_notes/localization/localization_context.dart';
import 'package:team_notes/presentation/hooks/use_error_until_edited.dart';
import 'package:team_notes/presentation/screens/teams/create_team_controller.dart';
import 'package:team_notes/presentation/widgets/form/tn_button.dart';
import 'package:team_notes/presentation/widgets/form/tn_dialog.dart';
import 'package:team_notes/presentation/widgets/form/tn_inline_error.dart';
import 'package:team_notes/presentation/widgets/form/tn_text_field.dart';

/// Pops with the new team's id.
class CreateTeamDialog extends HookConsumerWidget {
  const CreateTeamDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formKey = useMemoized(GlobalKey<FormState>.new);
    final nameController = useTextEditingController();
    final state = ref.watch(createTeamControllerProvider);
    final name = useValueListenable(nameController).text;
    final error = useErrorUntilEdited(state: state, input: name);

    Future<void> submit() async {
      if (state.isLoading || !(formKey.currentState?.validate() ?? false)) return;
      final teamId = await ref.read(createTeamControllerProvider.notifier).createTeam(name: nameController.text);
      if (teamId != null && context.mounted) Navigator.of(context).pop(teamId);
    }

    return TnDialog(
      title: context.loc.createTeamTitle,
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
        TnButton(text: context.loc.cancel, type: TnButtonType.text, isEnabled: !state.isLoading, onPressed: () => Navigator.of(context).pop()),
        TnButton(text: context.loc.createTeamSubmit, isLoading: state.isLoading, onPressed: submit),
      ],
    );
  }
}
