import 'package:material_ui/material_ui.dart';

extension TextStyleContext on BuildContext {
  TextTheme get textStyle => Theme.of(this).textTheme;
}
