import 'package:material_ui/material_ui.dart';
import 'package:team_notes/presentation/helpers/exception_translation_helper.dart';
import 'package:team_notes/presentation/styling/spacing_styles.dart';
import 'package:team_notes/presentation/styling/text_style_context.dart';
import 'package:team_notes/presentation/styling/tn_theme.dart';

/// An error shown inside a dialog, where a snack bar would sit under the modal barrier.
class TnInlineError extends StatelessWidget {
  const TnInlineError({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: SpacingStyles.mediumSpacing),
      child: Semantics(
        liveRegion: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline, color: context.color.errorInk),
            const SizedBox(width: SpacingStyles.smallSpacing),
            Expanded(
              child: Text(error.translatedMessage(context), style: context.textStyle.bodyMedium?.copyWith(color: context.color.errorInk)),
            ),
          ],
        ),
      ),
    );
  }
}
