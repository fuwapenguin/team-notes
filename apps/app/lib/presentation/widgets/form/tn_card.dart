import 'package:material_ui/material_ui.dart';
import 'package:team_notes/presentation/styling/elevation_styles.dart';
import 'package:team_notes/presentation/styling/radius_styles.dart';
import 'package:team_notes/presentation/styling/spacing_styles.dart';
import 'package:team_notes/presentation/styling/tn_theme.dart';

class TnCard extends StatelessWidget {
  const TnCard({super.key, required this.child, this.padding, this.onTap});

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: ElevationStyles.small,
      color: context.color.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: RadiusStyles.borderRadiusMediumLarge),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding ?? const EdgeInsets.all(SpacingStyles.containerPadding), child: child),
      ),
    );
  }
}
