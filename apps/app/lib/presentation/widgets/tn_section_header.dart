import 'package:material_ui/material_ui.dart';
import 'package:team_notes/presentation/styling/text_style_context.dart';
import 'package:team_notes/presentation/styling/tn_theme.dart';

enum TnSectionHeaderVariant { primary, muted }

class TnSectionHeader extends StatelessWidget {
  const TnSectionHeader({super.key, required this.label, this.variant = TnSectionHeaderVariant.primary});

  final String label;
  final TnSectionHeaderVariant variant;

  @override
  Widget build(BuildContext context) {
    final style = switch (variant) {
      TnSectionHeaderVariant.primary => context.textStyle.titleMedium?.copyWith(color: context.color.onSurface),
      TnSectionHeaderVariant.muted => context.textStyle.labelLarge?.copyWith(color: context.color.onSurfaceMuted),
    };
    return Semantics(header: true, child: Text(label, style: style));
  }
}
