import 'package:material_ui/material_ui.dart';

/// The platform font with the Material 3 type scale; titles a step bolder so a list reads at a glance.
class TextStyleTheme {
  /// The platform's fixed-width face, for raw data such as the export.
  static const String monospaceFamily = 'monospace';

  static TextTheme forBrightness({required Brightness brightness}) {
    final base = brightness == Brightness.light ? Typography.material2021().black : Typography.material2021().white;
    return base.copyWith(
      titleLarge: base.titleLarge?.copyWith(fontWeight: FontWeight.w600),
      titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    );
  }
}
