import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/domain/user/tn_user.dart';
import 'package:team_notes/localization/localization_context.dart';
import 'package:team_notes/presentation/routing/routing_names.dart';
import 'package:team_notes/presentation/screens/authentication/sign_up_controller.dart';
import 'package:team_notes/presentation/styling/spacing_styles.dart';
import 'package:team_notes/presentation/styling/text_style_context.dart';
import 'package:team_notes/presentation/widgets/form/tn_button.dart';
import 'package:team_notes/presentation/widgets/form/tn_password_text_field.dart';
import 'package:team_notes/presentation/widgets/form/tn_text_field.dart';
import 'package:team_notes/presentation/widgets/scaffolds/tn_auth_scaffold.dart';
import 'package:team_notes/presentation/widgets/tn_snack_bar.dart';

class SignUpScreen extends HookConsumerWidget {
  const SignUpScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formKey = useMemoized(GlobalKey<FormState>.new);
    final nameController = useTextEditingController();
    final emailController = useTextEditingController();
    final passwordController = useTextEditingController();
    final confirmController = useTextEditingController();
    final state = ref.watch(signUpControllerProvider);

    ref.listen(signUpControllerProvider, (_, next) {
      if (next case AsyncError(:final error)) TnSnackBar.showError(context: context, exception: error);
    });

    void submit() {
      if (state.isLoading || !(formKey.currentState?.validate() ?? false)) return;
      ref.read(signUpControllerProvider.notifier).signUp(displayName: nameController.text, email: emailController.text, password: passwordController.text);
    }

    return TnAuthScaffold(
      child: AutofillGroup(
        child: Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(header: true, child: Text(context.loc.signUpTitle, style: context.textStyle.headlineSmall)),
              const SizedBox(height: SpacingStyles.largeSpacing),
              TnTextField(
                label: context.loc.displayNameLabel,
                controller: nameController,
                maxLength: UserLimits.displayNameMaxLength,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
              ),
              const SizedBox(height: SpacingStyles.mediumSpacing),
              TnTextField(
                label: context.loc.emailLabel,
                controller: emailController,
                isEmail: true,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
              ),
              const SizedBox(height: SpacingStyles.mediumSpacing),
              TnPasswordTextField(
                controller: passwordController,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
              ),
              const SizedBox(height: SpacingStyles.mediumSpacing),
              TnPasswordTextField(
                label: context.loc.confirmPasswordLabel,
                controller: confirmController,
                validateMinLength: false,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => submit(),
                validator: (value) => value == passwordController.text ? null : context.loc.passwordsDoNotMatch,
              ),
              const SizedBox(height: SpacingStyles.largeSpacing),
              TnButton(text: context.loc.signUpButton, isLoading: state.isLoading, onPressed: submit),
              const SizedBox(height: SpacingStyles.smallSpacing),
              TnButton(
                text: context.loc.signUpHaveAccount,
                type: TnButtonType.text,
                isEnabled: !state.isLoading,
                onPressed: () => context.goNamed(RoutingNames.signIn.name),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
