import 'package:material_ui/material_ui.dart';
import 'package:team_notes/presentation/styling/radius_styles.dart';
import 'package:team_notes/presentation/styling/stroke_styles.dart';
import 'package:team_notes/presentation/styling/text_style_theme.dart';

extension TnThemeContext on BuildContext {
  ColorScheme get color => Theme.of(this).colorScheme;
}

extension TnColorScheme on ColorScheme {
  // Secondary text at 4.5:1 or better on `surface`; fading onSurface with alpha falls below that.
  Color get onSurfaceMuted => onSurfaceVariant;

  // Red written as text or an icon; the dark `error` fill is too light to read as text on a dark surface.
  Color get errorInk => brightness == Brightness.light ? error : const Color(0xFFFFB4AB);

  Color get success => brightness == Brightness.light ? const Color(0xFF1E6B3A) : const Color(0xFF8BD6A0);

  Color get onSuccess => brightness == Brightness.light ? const Color(0xFFFFFFFF) : const Color(0xFF00391A);
}

class TnTheme {
  static const ColorScheme _lightScheme = ColorScheme.light(
    primary: Color(0xFF2F56B8),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFDCE2FF),
    onPrimaryContainer: Color(0xFF0B1F5C),
    secondary: Color(0xFF52607A),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFD7E2FF),
    onSecondaryContainer: Color(0xFF0F1C32),
    tertiary: Color(0xFF6B5778),
    onTertiary: Color(0xFFFFFFFF),
    surface: Color(0xFFFAF9FD),
    onSurface: Color(0xFF1A1B20),
    onSurfaceVariant: Color(0xFF44474F),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF4F3F8),
    surfaceContainer: Color(0xFFEEEDF2),
    surfaceContainerHigh: Color(0xFFE8E7EC),
    surfaceContainerHighest: Color(0xFFE2E2E7),
    outline: Color(0xFF74777F),
    outlineVariant: Color(0xFFC4C6D0),
    error: Color(0xFFB3261E),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFF9DEDC),
    onErrorContainer: Color(0xFF410E0B),
    inverseSurface: Color(0xFF2F3036),
    onInverseSurface: Color(0xFFF1F0F6),
    inversePrimary: Color(0xFFB4C5FF),
  );

  static const ColorScheme _darkScheme = ColorScheme.dark(
    primary: Color(0xFFB4C5FF),
    onPrimary: Color(0xFF0E2A6E),
    primaryContainer: Color(0xFF173F99),
    onPrimaryContainer: Color(0xFFDCE2FF),
    secondary: Color(0xFFBAC6E6),
    onSecondary: Color(0xFF243048),
    secondaryContainer: Color(0xFF3A4760),
    onSecondaryContainer: Color(0xFFD7E2FF),
    tertiary: Color(0xFFD7BDE4),
    onTertiary: Color(0xFF3C2947),
    surface: Color(0xFF121318),
    onSurface: Color(0xFFE3E2E8),
    onSurfaceVariant: Color(0xFFC4C6D0),
    surfaceContainerLowest: Color(0xFF0D0E13),
    surfaceContainerLow: Color(0xFF1A1B20),
    surfaceContainer: Color(0xFF1E1F25),
    surfaceContainerHigh: Color(0xFF292A2F),
    surfaceContainerHighest: Color(0xFF34343A),
    outline: Color(0xFF8E9099),
    outlineVariant: Color(0xFF44474F),
    error: Color(0xFFF2B8B5),
    onError: Color(0xFF601410),
    errorContainer: Color(0xFF8C1D18),
    onErrorContainer: Color(0xFFF9DEDC),
    inverseSurface: Color(0xFFE3E2E8),
    onInverseSurface: Color(0xFF2F3036),
    inversePrimary: Color(0xFF2F56B8),
  );

  static ThemeData get light => _theme(colorScheme: _lightScheme);

  static ThemeData get dark => _theme(colorScheme: _darkScheme);

  static ThemeData _theme({required ColorScheme colorScheme}) {
    return ThemeData(
      brightness: colorScheme.brightness,
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      textTheme: TextStyleTheme.forBrightness(brightness: colorScheme.brightness),
      inputDecorationTheme: _inputDecorationTheme(colorScheme: colorScheme),
    );
  }

  // One home for the field's fill and borders: TnTextField and TnDropdown take them from here.
  static InputDecorationTheme _inputDecorationTheme({required ColorScheme colorScheme}) {
    OutlineInputBorder outline({required Color color, required double width}) => OutlineInputBorder(
      borderRadius: RadiusStyles.borderRadiusMedium,
      borderSide: BorderSide(color: color, width: width),
    );
    return InputDecorationTheme(
      filled: true,
      fillColor: colorScheme.surfaceContainerLow,
      border: outline(color: colorScheme.outline, width: StrokeStyles.hairline),
      enabledBorder: outline(color: colorScheme.outline, width: StrokeStyles.hairline),
      focusedBorder: outline(color: colorScheme.primary, width: StrokeStyles.focusRing),
      errorBorder: outline(color: colorScheme.errorInk, width: StrokeStyles.hairline),
      focusedErrorBorder: outline(color: colorScheme.errorInk, width: StrokeStyles.focusRing),
      errorStyle: TextStyle(color: colorScheme.errorInk),
      errorMaxLines: 3,
    );
  }
}
