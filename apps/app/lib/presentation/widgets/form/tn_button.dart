import 'package:material_ui/material_ui.dart';
import 'package:team_notes/presentation/styling/elevation_styles.dart';
import 'package:team_notes/presentation/styling/radius_styles.dart';
import 'package:team_notes/presentation/styling/size_styles.dart';
import 'package:team_notes/presentation/styling/spacing_styles.dart';
import 'package:team_notes/presentation/styling/text_style_context.dart';
import 'package:team_notes/presentation/styling/tn_theme.dart';

/// One [filled] button per screen. A destructive action is [destructive], never filled.
enum TnButtonType { filled, outline, text, destructive }

class TnButton extends StatelessWidget {
  const TnButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.type = TnButtonType.filled,
    this.isEnabled = true,
    this.isLoading = false,
    this.leadingIcon,
  });

  final String text;
  final VoidCallback onPressed;
  final TnButtonType type;
  final bool isEnabled;
  final bool isLoading;
  final IconData? leadingIcon;

  bool get _interactive => isEnabled && !isLoading;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(borderRadius: RadiusStyles.borderRadiusMedium);
    const padding = EdgeInsets.symmetric(vertical: SpacingStyles.compactSpacing, horizontal: SpacingStyles.mediumSpacing);
    final foreground = switch (type) {
      TnButtonType.filled => context.color.onPrimary,
      TnButtonType.outline || TnButtonType.text => context.color.primary,
      TnButtonType.destructive => context.color.errorInk,
    };
    final onPressedOrNull = _interactive ? onPressed : null;
    final child = _content(context: context, foreground: foreground);

    return switch (type) {
      TnButtonType.filled => FilledButton(
        onPressed: onPressedOrNull,
        style: FilledButton.styleFrom(
          shape: shape,
          padding: padding,
          elevation: ElevationStyles.none,
          // A loading button keeps its fill, so the spinner sits on the colour its ink was chosen for.
          disabledBackgroundColor: isLoading ? context.color.primary : null,
        ),
        child: child,
      ),
      TnButtonType.outline || TnButtonType.destructive => OutlinedButton(
        onPressed: onPressedOrNull,
        style: OutlinedButton.styleFrom(
          shape: shape,
          padding: padding,
          foregroundColor: foreground,
          side: BorderSide(color: _interactive ? foreground : context.color.outlineVariant),
        ),
        child: child,
      ),
      TnButtonType.text => TextButton(
        onPressed: onPressedOrNull,
        style: TextButton.styleFrom(shape: shape, padding: padding, foregroundColor: foreground),
        child: child,
      ),
    };
  }

  Widget _content({required BuildContext context, required Color foreground}) {
    if (isLoading) {
      // The spinner replaces the label visually, not for a screen reader.
      return Semantics(
        label: text,
        excludeSemantics: true,
        child: SizedBox.square(
          dimension: SizeStyles.inlineLoaderSize,
          child: CircularProgressIndicator(strokeWidth: SizeStyles.inlineLoaderStroke, valueColor: AlwaysStoppedAnimation<Color>(foreground)),
        ),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (leadingIcon != null) ...[
          Icon(leadingIcon),
          const SizedBox(width: SpacingStyles.smallSpacing),
        ],
        Flexible(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: context.textStyle.labelLarge?.copyWith(color: _interactive ? foreground : null),
          ),
        ),
      ],
    );
  }
}
