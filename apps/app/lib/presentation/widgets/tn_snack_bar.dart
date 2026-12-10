import 'package:material_ui/material_ui.dart';
import 'package:team_notes/presentation/helpers/exception_translation_helper.dart';
import 'package:team_notes/presentation/styling/text_style_context.dart';
import 'package:team_notes/presentation/styling/tn_theme.dart';

class TnSnackBar {
  static void showError({required BuildContext context, required Object exception}) {
    _show(
      messenger: ScaffoldMessenger.of(context),
      message: exception.translatedMessage(context),
      background: context.color.error,
      foreground: context.color.onError,
    );
  }

  static void showSuccess({required BuildContext context, required String message}) {
    showSuccessOn(messenger: ScaffoldMessenger.of(context), colors: context.color, message: message);
  }

  /// For a success that lands after the screen is gone: the caller captures the messenger and colours before the await.
  static void showSuccessOn({required ScaffoldMessengerState messenger, required ColorScheme colors, required String message}) {
    _show(messenger: messenger, message: message, background: colors.success, foreground: colors.onSuccess);
  }

  static void _show({required ScaffoldMessengerState messenger, required String message, required Color background, required Color foreground}) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, style: messenger.context.textStyle.bodyMedium?.copyWith(color: foreground)),
          backgroundColor: background,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }
}
