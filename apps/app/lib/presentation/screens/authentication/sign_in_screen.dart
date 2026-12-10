import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/localization/localization_context.dart';
import 'package:team_notes/presentation/routing/routing_names.dart';
import 'package:team_notes/presentation/screens/authentication/sign_in_controller.dart';
import 'package:team_notes/presentation/styling/spacing_styles.dart';
import 'package:team_notes/presentation/styling/text_style_context.dart';
import 'package:team_notes/presentation/widgets/form/tn_button.dart';
import 'package:team_notes/presentation/widgets/form/tn_password_text_field.dart';
import 'package:team_notes/presentation/widgets/form/tn_text_field.dart';
import 'package:team_notes/presentation/widgets/scaffolds/tn_auth_scaffold.dart';
import 'package:team_notes/presentation/widgets/tn_snack_bar.dart';

class SignInScreen extends HookConsumerWidget {
  const SignInScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formKey = useMemoized(GlobalKey<FormState>.new);
    final emailController = useTextEditingController();
    final passwordController = useTextEditingController();
    final state = ref.watch(signInControllerProvider);

    ref.listen(signInControllerProvider, (_, next) {
      if (next case AsyncError(:final error)) TnSnackBar.showError(context: context, exception: error);
    });

    void submit() {
      if (state.isLoading || !(formKey.currentState?.validate() ?? false)) return;
      ref.read(signInControllerProvider.notifier).signIn(email: emailController.text, password: passwordController.text);
    }

    return TnAuthScaffold(
      child: AutofillGroup(
        child: Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(header: true, child: Text(context.loc.signInTitle, style: context.textStyle.headlineSmall)),
              const SizedBox(height: SpacingStyles.largeSpacing),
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
                validateMinLength: false,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => submit(),
                autofillHints: const [AutofillHints.password],
              ),
              const SizedBox(height: SpacingStyles.largeSpacing),
              TnButton(text: context.loc.signInButton, isLoading: state.isLoading, onPressed: submit),
              const SizedBox(height: SpacingStyles.smallSpacing),
              TnButton(
                text: context.loc.signInNoAccount,
                type: TnButtonType.text,
                isEnabled: !state.isLoading,
                onPressed: () => context.goNamed(RoutingNames.signUp.name),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
