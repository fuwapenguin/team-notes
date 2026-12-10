import 'package:material_ui/material_ui.dart';
import 'package:team_notes/presentation/styling/elevation_styles.dart';
import 'package:team_notes/presentation/styling/radius_styles.dart';
import 'package:team_notes/presentation/styling/size_styles.dart';
import 'package:team_notes/presentation/styling/spacing_styles.dart';
import 'package:team_notes/presentation/styling/text_style_context.dart';
import 'package:team_notes/presentation/styling/tn_theme.dart';

/// A title, a body and an action row. The body scrolls when the keyboard leaves too little room.
class TnDialog extends StatelessWidget {
  const TnDialog({super.key, required this.title, required this.content, required this.actions});

  final String title;
  final Widget content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      elevation: ElevationStyles.large,
      backgroundColor: context.color.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: RadiusStyles.borderRadiusLarge),
      insetPadding: const EdgeInsets.all(SpacingStyles.mediumSpacing),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: SizeStyles.dialogMaxWidth),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(SpacingStyles.largeSpacing),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: context.textStyle.titleLarge?.copyWith(color: context.color.onSurface)),
              const SizedBox(height: SpacingStyles.mediumSpacing),
              content,
              const SizedBox(height: SpacingStyles.largeSpacing),
              Wrap(alignment: WrapAlignment.end, spacing: SpacingStyles.smallSpacing, runSpacing: SpacingStyles.smallSpacing, children: actions),
            ],
          ),
        ),
      ),
    );
  }
}

Future<T?> showTnDialog<T>({required BuildContext context, required WidgetBuilder builder, bool barrierDismissible = true}) {
  return showDialog<T>(context: context, barrierDismissible: barrierDismissible, builder: builder);
}
