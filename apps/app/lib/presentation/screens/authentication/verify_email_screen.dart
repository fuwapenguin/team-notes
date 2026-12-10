import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/localization/localization_context.dart';
import 'package:team_notes/presentation/routing/routing_names.dart';
import 'package:team_notes/presentation/screens/account/sign_out_controller.dart';
import 'package:team_notes/presentation/screens/authentication/resend_verification_email_controller.dart';
import 'package:team_notes/presentation/screens/authentication/verify_email_controller.dart';
import 'package:team_notes/presentation/styling/spacing_styles.dart';
import 'package:team_notes/presentation/styling/text_style_context.dart';
import 'package:team_notes/presentation/styling/tn_theme.dart';
import 'package:team_notes/presentation/widgets/form/tn_button.dart';
import 'package:team_notes/presentation/widgets/scaffolds/tn_auth_scaffold.dart';
import 'package:team_notes/presentation/widgets/tn_snack_bar.dart';

/// Shown to a signed-in account until its email is verified; the router keeps it here.
class VerifyEmailScreen extends ConsumerWidget {
  const VerifyEmailScreen({super.key});

  static const confirmButtonKey = ValueKey('verifyEmail.confirm');
  static const resendButtonKey = ValueKey('verifyEmail.resend');
  static const accountButtonKey = ValueKey('verifyEmail.account');
  static const signOutButtonKey = ValueKey('verifyEmail.signOut');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final email = ref.watch(verifyEmailAddressProvider);
    final confirming = ref.watch(verifyEmailControllerProvider).isLoading;
    final resend = ref.watch(resendVerificationEmailControllerProvider);
    final signingOut = ref.watch(signOutControllerProvider).isLoading;
    final busy = confirming || resend.isLoading || signingOut;
    final cooldownSeconds = resend.value ?? 0;

    void showError(AsyncValue<Object?> next) {
      if (next case AsyncError(:final error)) TnSnackBar.showError(context: context, exception: error);
    }

    ref
      ..listen(verifyEmailControllerProvider, (_, next) => showError(next))
      ..listen(signOutControllerProvider, (_, next) => showError(next))
      ..listen(resendVerificationEmailControllerProvider, (previous, next) {
        showError(next);
        if ((previous?.isLoading ?? false) && next is AsyncData<int>) TnSnackBar.showSuccess(context: context, message: context.loc.verifyEmailSent);
      });

    return TnAuthScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(header: true, child: Text(context.loc.verifyEmailTitle, style: context.textStyle.headlineSmall)),
          const SizedBox(height: SpacingStyles.mediumSpacing),
          Text(email == null ? context.loc.verifyEmailBodyNoAddress : context.loc.verifyEmailBody(email), style: context.textStyle.bodyMedium),
          const SizedBox(height: SpacingStyles.smallSpacing),
          Text(context.loc.verifyEmailSpamHint, style: context.textStyle.bodySmall?.copyWith(color: context.color.onSurfaceMuted)),
          const SizedBox(height: SpacingStyles.largeSpacing),
          TnButton(
            key: confirmButtonKey,
            text: context.loc.verifyEmailConfirmButton,
            isLoading: confirming,
            isEnabled: !busy,
            onPressed: () => ref.read(verifyEmailControllerProvider.notifier).confirmVerified(),
          ),
          const SizedBox(height: SpacingStyles.smallSpacing),
          TnButton(
            key: resendButtonKey,
            text: cooldownSeconds > 0 ? context.loc.verifyEmailResendCooldown(cooldownSeconds) : context.loc.verifyEmailResendButton,
            type: TnButtonType.outline,
            isLoading: resend.isLoading,
            isEnabled: !busy && cooldownSeconds == 0,
            onPressed: () => ref.read(resendVerificationEmailControllerProvider.notifier).resend(),
          ),
          const SizedBox(height: SpacingStyles.smallSpacing),
          TnButton(
            key: accountButtonKey,
            text: context.loc.verifyEmailAccountButton,
            type: TnButtonType.text,
            leadingIcon: Icons.account_circle_outlined,
            isEnabled: !busy,
            onPressed: () => context.pushNamed(RoutingNames.account.name),
          ),
          const SizedBox(height: SpacingStyles.smallSpacing),
          TnButton(
            key: signOutButtonKey,
            text: context.loc.signOut,
            type: TnButtonType.text,
            leadingIcon: Icons.logout,
            isLoading: signingOut,
            isEnabled: !busy,
            onPressed: () => ref.read(signOutControllerProvider.notifier).signOut(),
          ),
        ],
      ),
    );
  }
}
