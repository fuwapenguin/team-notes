import 'package:material_ui/material_ui.dart';

/// The corner scale: 4, 8, 12, 16 and full.
class RadiusStyles {
  static const double radiusSmall = 4;
  static final BorderRadius borderRadiusSmall = BorderRadius.circular(radiusSmall);

  /// Buttons and fields.
  static const double radiusMedium = 8;
  static final BorderRadius borderRadiusMedium = BorderRadius.circular(radiusMedium);

  /// Cards and rows.
  static const double radiusMediumLarge = 12;
  static final BorderRadius borderRadiusMediumLarge = BorderRadius.circular(radiusMediumLarge);

  /// Dialogs and sheets.
  static const double radiusLarge = 16;
  static final BorderRadius borderRadiusLarge = BorderRadius.circular(radiusLarge);

  static const double radiusFull = 100;
  static final BorderRadius borderRadiusFull = BorderRadius.circular(radiusFull);
}
