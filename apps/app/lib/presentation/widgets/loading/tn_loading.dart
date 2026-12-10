import 'package:material_ui/material_ui.dart';
import 'package:team_notes/presentation/styling/loading_size_styles.dart';
import 'package:team_notes/presentation/styling/size_styles.dart';
import 'package:team_notes/presentation/styling/spacing_styles.dart';
import 'package:team_notes/presentation/styling/text_style_context.dart';
import 'package:team_notes/presentation/styling/tn_theme.dart';

/// The loader for anything that fills a region. [message] must already be localized; the widget owns no strings.
class TnLoading extends StatelessWidget {
  const TnLoading({super.key, this.message, this.size = LoadingSizeStyles.large});

  final String? message;
  final double size;

  @override
  Widget build(BuildContext context) {
    final caption = message;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: size,
          child: CircularProgressIndicator(strokeWidth: SizeStyles.inlineLoaderStroke * 2, color: context.color.primary),
        ),
        if (caption != null) ...[
          const SizedBox(height: SpacingStyles.mediumSpacing),
          Text(caption, style: context.textStyle.bodyMedium?.copyWith(color: context.color.onSurfaceMuted)),
        ],
      ],
    );
  }
}
