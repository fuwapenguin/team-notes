import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/localization/localization_context.dart';
import 'package:team_notes/presentation/styling/spacing_styles.dart';
import 'package:team_notes/presentation/styling/text_style_context.dart';
import 'package:team_notes/presentation/styling/tn_theme.dart';

final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

class TnTextField extends HookWidget {
  const TnTextField({
    super.key,
    required this.label,
    this.controller,
    this.hintText,
    this.isRequired = true,
    this.isEmail = false,
    this.isPassword = false,
    this.maxLength,
    this.maxLines = 1,
    this.minLines,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.validator,
    this.readOnly = false,
    this.autofillHints,
    this.autofocus = false,
  });

  final String label;
  final TextEditingController? controller;
  final String? hintText;
  final bool isRequired;
  final bool isEmail;

  /// Use [TnPasswordTextField]; this flag is its implementation.
  final bool isPassword;

  /// Stops input at this many characters and checks it again on submit, the limit the rules enforce.
  final int? maxLength;

  final int? maxLines;
  final int? minLines;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final void Function(String)? onSubmitted;

  /// Runs after the built-in checks pass.
  final String? Function(String value)? validator;

  /// Shown, selectable, not editable: a viewer reading a note.
  final bool readOnly;

  final Iterable<String>? autofillHints;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final obscured = useState(isPassword);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: context.textStyle.labelLarge?.copyWith(color: context.color.onSurface)),
        const SizedBox(height: SpacingStyles.smallSpacing),
        TextFormField(
          controller: controller,
          readOnly: readOnly,
          autofocus: autofocus,
          obscureText: obscured.value,
          keyboardType: keyboardType ?? (isEmail ? TextInputType.emailAddress : null),
          textInputAction: textInputAction,
          onFieldSubmitted: onSubmitted,
          autofillHints: autofillHints,
          maxLines: isPassword ? 1 : maxLines,
          minLines: minLines,
          style: context.textStyle.bodyLarge?.copyWith(color: context.color.onSurface),
          inputFormatters: [if (maxLength != null) LengthLimitingTextInputFormatter(maxLength)],
          decoration: InputDecoration(
            hintText: hintText,
            suffixIcon: isPassword
                ? IconButton(
                    tooltip: obscured.value ? context.loc.showPassword : context.loc.hidePassword,
                    icon: Icon(obscured.value ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: context.color.onSurfaceMuted),
                    onPressed: () => obscured.value = !obscured.value,
                  )
                : readOnly
                ? Icon(Icons.lock_outline, color: context.color.onSurfaceMuted)
                : null,
          ),
          validator: (value) {
            final text = value ?? '';
            // Trimmed: a title of three spaces is as empty as no title.
            if (isRequired && text.trim().isEmpty) return context.loc.fieldRequired;
            if (text.isEmpty) return null;
            if (maxLength != null && text.length > maxLength!) return context.loc.fieldTooLong(maxLength!);
            if (isEmail && !_emailPattern.hasMatch(text.trim())) return context.loc.emailInvalid;
            return validator?.call(text);
          },
        ),
      ],
    );
  }
}
