import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/domain/team/team.dart';
import 'package:team_notes/localization/localization_context.dart';
import 'package:team_notes/presentation/hooks/use_error_until_edited.dart';
import 'package:team_notes/presentation/helpers/team_role_labels.dart';
import 'package:team_notes/presentation/screens/members/add_member_controller.dart';
import 'package:team_notes/presentation/styling/spacing_styles.dart';
import 'package:team_notes/presentation/widgets/form/tn_button.dart';
import 'package:team_notes/presentation/widgets/form/tn_dialog.dart';
import 'package:team_notes/presentation/widgets/form/tn_dropdown.dart';
import 'package:team_notes/presentation/widgets/form/tn_inline_error.dart';
import 'package:team_notes/presentation/widgets/form/tn_text_field.dart';

/// Pops with true when the member was added; a refusal stays in the dialog, above the actions.
class AddMemberDialog extends HookConsumerWidget {
  const AddMemberDialog({super.key, required this.team});

  final Team team;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formKey = useMemoized(GlobalKey<FormState>.new);
    final emailController = useTextEditingController();
    final role = useState(TeamRole.editor);
    final state = ref.watch(addMemberControllerProvider);
    final email = useValueListenable(emailController).text;
    final error = useErrorUntilEdited(state: state, input: (email, role.value));

    Future<void> submit() async {
      if (state.isLoading || !(formKey.currentState?.validate() ?? false)) return;
      final added = await ref.read(addMemberControllerProvider.notifier).addMember(team: team, email: emailController.text, role: role.value);
      if (added && context.mounted) Navigator.of(context).pop(true);
    }

    return TnDialog(
      title: context.loc.addMemberTitle,
      content: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            TnTextField(label: context.loc.emailLabel, controller: emailController, isEmail: true, autofocus: true, textInputAction: TextInputAction.next),
            const SizedBox(height: SpacingStyles.mediumSpacing),
            TnDropdown<TeamRole>(
              label: context.loc.memberRoleLabel,
              value: role.value,
              items: assignableTeamRoles,
              itemLabel: (item) => teamRoleLabel(loc: context.loc, role: item),
              onChanged: (selected) => role.value = selected,
            ),
            if (error != null) TnInlineError(error: error),
          ],
        ),
      ),
      actions: [
        TnButton(text: context.loc.cancel, type: TnButtonType.text, isEnabled: !state.isLoading, onPressed: () => Navigator.of(context).pop(false)),
        TnButton(text: context.loc.addMemberSubmit, isLoading: state.isLoading, onPressed: submit),
      ],
    );
  }
}
