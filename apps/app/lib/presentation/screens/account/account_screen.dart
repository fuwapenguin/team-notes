import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/domain/account/account_export.dart';
import 'package:team_notes/localization/localization_context.dart';
import 'package:team_notes/presentation/routing/routing_names.dart';
import 'package:team_notes/presentation/screens/account/delete_account_controller.dart';
import 'package:team_notes/presentation/screens/account/export_data_controller.dart';
import 'package:team_notes/presentation/screens/account/sign_out_controller.dart';
import 'package:team_notes/presentation/styling/size_styles.dart';
import 'package:team_notes/presentation/styling/spacing_styles.dart';
import 'package:team_notes/presentation/styling/text_style_context.dart';
import 'package:team_notes/presentation/styling/text_style_theme.dart';
import 'package:team_notes/presentation/styling/tn_theme.dart';
import 'package:team_notes/presentation/widgets/form/tn_button.dart';
import 'package:team_notes/presentation/widgets/form/tn_card.dart';
import 'package:team_notes/presentation/widgets/form/tn_dialog.dart';
import 'package:team_notes/presentation/widgets/page/tn_state.dart';
import 'package:team_notes/presentation/widgets/scaffolds/tn_scaffold.dart';
import 'package:team_notes/presentation/widgets/tn_section_header.dart';
import 'package:team_notes/presentation/widgets/tn_snack_bar.dart';

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final exporting = ref.watch(exportDataControllerProvider).isLoading;
    final deleting = ref.watch(deleteAccountControllerProvider).isLoading;
    final signingOut = ref.watch(signOutControllerProvider).isLoading;
    final busy = exporting || deleting || signingOut;

    void showError(AsyncValue<Object?> next) {
      if (next case AsyncError(:final error)) TnSnackBar.showError(context: context, exception: error);
    }

    ref
      ..listen(exportDataControllerProvider, (_, next) => showError(next))
      ..listen(deleteAccountControllerProvider, (_, next) => showError(next))
      ..listen(signOutControllerProvider, (_, next) => showError(next));

    Future<void> exportData() async {
      final export = await ref.read(exportDataControllerProvider.notifier).exportMyData();
      if (export == null || !context.mounted) return;
      await showTnDialog<void>(
        context: context,
        builder: (_) => ExportResultDialog(export: export),
      );
    }

    Future<void> deleteAccount() async {
      final confirmed = await showTnDialog<bool>(
        context: context,
        builder: (dialogContext) => TnDialog(
          title: context.loc.deleteAccountConfirmTitle,
          content: Text(context.loc.deleteAccountConfirmBody),
          actions: [
            TnButton(text: context.loc.cancel, type: TnButtonType.text, onPressed: () => Navigator.of(dialogContext).pop(false)),
            TnButton(text: context.loc.deleteAccountConfirm, type: TnButtonType.destructive, onPressed: () => Navigator.of(dialogContext).pop(true)),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final colors = context.color;
      final message = context.loc.accountDeleted;
      final deleted = await ref.read(deleteAccountControllerProvider.notifier).deleteMyAccount();
      // The screen may already be gone: the sign-out moves the router to sign-in.
      if (deleted) TnSnackBar.showSuccessOn(messenger: messenger, colors: colors, message: message);
    }

    return TnScaffold(
      title: context.loc.accountTitle,
      leading: BackButton(onPressed: () => context.canPop() ? context.pop() : context.goNamed(RoutingNames.teams.name)),
      body: ListView(
        padding: const EdgeInsets.all(SpacingStyles.mediumSpacing),
        children: [
          TnSectionHeader(label: context.loc.profileSection),
          const SizedBox(height: SpacingStyles.smallSpacing),
          TnCard(
            child: switch ((user.value, user.hasError, user.hasValue)) {
              (final profile?, _, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(profile.displayName, style: context.textStyle.titleMedium),
                  const SizedBox(height: SpacingStyles.extraSmallSpacing),
                  Text(profile.email, style: context.textStyle.bodyMedium?.copyWith(color: context.color.onSurfaceMuted)),
                ],
              ),
              (null, true, _) => TnState.error(body: context.loc.accountLoadError, onRetry: () => ref.invalidate(currentUserProvider)),
              // Signed in without a profile document: the email from the sign-in is all there is to show.
              (null, false, true) => Text(ref.read(tnAuthServiceProvider).currentUserEmail ?? '', style: context.textStyle.bodyMedium),
              _ => const TnState.loading(),
            },
          ),
          const SizedBox(height: SpacingStyles.largeSpacing),
          TnSectionHeader(label: context.loc.privacySection),
          const SizedBox(height: SpacingStyles.smallSpacing),
          _ActionCard(
            title: context.loc.exportDataTitle,
            body: context.loc.exportDataBody,
            action: TnButton(text: context.loc.exportDataButton, type: TnButtonType.outline, isLoading: exporting, isEnabled: !busy, onPressed: exportData),
          ),
          const SizedBox(height: SpacingStyles.compactSpacing),
          _ActionCard(
            title: context.loc.deleteAccountTitle,
            body: context.loc.deleteAccountBody,
            action: TnButton(
              text: context.loc.deleteAccountButton,
              type: TnButtonType.destructive,
              isLoading: deleting,
              isEnabled: !busy,
              onPressed: deleteAccount,
            ),
          ),
          const SizedBox(height: SpacingStyles.extraLargeSpacing),
          TnButton(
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

class _ActionCard extends StatelessWidget {
  const _ActionCard({required this.title, required this.body, required this.action});

  final String title;
  final String body;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return TnCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: context.textStyle.titleMedium),
          const SizedBox(height: SpacingStyles.extraSmallSpacing),
          Text(body, style: context.textStyle.bodyMedium?.copyWith(color: context.color.onSurfaceMuted)),
          const SizedBox(height: SpacingStyles.compactSpacing),
          Align(alignment: AlignmentDirectional.centerEnd, child: action),
        ],
      ),
    );
  }
}

class ExportResultDialog extends StatelessWidget {
  const ExportResultDialog({super.key, required this.export});

  final AccountExport export;

  @override
  Widget build(BuildContext context) {
    final json = export.toPrettyJson();
    return TnDialog(
      title: context.loc.exportReadyTitle,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(context.loc.exportSummary(export.teamCount, export.noteCount), style: context.textStyle.bodyMedium),
          const SizedBox(height: SpacingStyles.compactSpacing),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: SizeStyles.exportPreviewMaxHeight),
            child: SingleChildScrollView(
              child: SelectableText(json, style: context.textStyle.bodySmall?.copyWith(fontFamily: TextStyleTheme.monospaceFamily)),
            ),
          ),
        ],
      ),
      actions: [
        TnButton(
          text: context.loc.copyToClipboard,
          type: TnButtonType.outline,
          leadingIcon: Icons.copy,
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: json));
            if (context.mounted) TnSnackBar.showSuccess(context: context, message: context.loc.copiedToClipboard);
          },
        ),
        TnButton(text: context.loc.close, onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }
}
